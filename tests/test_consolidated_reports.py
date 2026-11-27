"""Verify query scoping and pagination without starting external services."""
import ast
import re
from datetime import datetime, timezone
from pathlib import Path
from types import SimpleNamespace
from typing import Optional
from unittest import IsolatedAsyncioTestCase
from unittest.mock import AsyncMock, MagicMock, Mock, patch


class _ObjectId:
    @staticmethod
    def is_valid(value):
        return bool(re.fullmatch(r"[a-f0-9]{24}", value))

    def __init__(self, value):
        self.value = value
        self.generation_time = datetime(2026, 11, 23, 12, tzinfo=timezone.utc)


class _HttpError(Exception):
    def __init__(self, status_code, detail):
        self.status_code = status_code
        super().__init__(detail)


class ConsolidatedReportTests(IsolatedAsyncioTestCase):
    def setUp(self):
        source = Path(__file__).resolve().parents[1] / "Main.py"
        tree = ast.parse(source.read_text(encoding="utf-8-sig"))
        names = {
            "listar_consolidado", "obtener_registro_consolidado", "_completar_registros",
            "_completar_fecha_creacion", "actualizar_reporte",
        }
        functions = [node for node in tree.body
                     if isinstance(node, (ast.AsyncFunctionDef, ast.FunctionDef))
                     and node.name in names]
        for node in functions:
            node.decorator_list.clear()

        self.collection = Mock()
        self.collection.find_one = AsyncMock()
        self.cursor = self.collection.find.return_value
        self.cursor.sort.return_value = self.cursor
        self.cursor.limit.return_value = self.cursor
        self.cursor.to_list = AsyncMock()
        self.connection = AsyncMock()
        self.pool = MagicMock()
        self.pool.acquire.return_value.__aenter__.return_value = self.connection
        self.scope = {
            "Query": lambda default, **kwargs: default,
            "Form": lambda default: default,
            "Depends": lambda dependency: None,
            "verificar_token": Mock(),
            "Optional": Optional,
            "ObjectId": _ObjectId,
            "HTTPException": _HttpError,
            "re": re,
            "datetime": datetime,
            "timezone": timezone,
            "mongo_client": SimpleNamespace(bichos_db=SimpleNamespace(reportes=self.collection)),
            "pg_pool": self.pool,
        }
        exec(compile(ast.Module(body=functions, type_ignores=[]), str(source), "exec"), self.scope)

    async def test_page_scopes_both_stores_and_omits_photo(self):
        self.cursor.to_list.return_value = [
            {"_id": "b" * 24, "id_reporte": "own", "uid_usuario": "owner"},
            {"_id": "a" * 24, "id_reporte": "next", "uid_usuario": "owner"},
        ]
        self.connection.fetch.return_value = [
            {"id_reporte": "own", "latitud": 0.0, "longitud": -72.0},
        ]
        result = await self.scope["listar_consolidado"](
            q="A.*", tipo="bitacora", cursor="c" * 24, limite=1,
            usuario={"uid": "owner"},
        )
        filtro, projection = self.collection.find.call_args.args
        self.assertEqual(filtro["uid_usuario"], "owner")
        self.assertEqual(filtro["_id"]["$lt"].value, "c" * 24)
        self.assertEqual(filtro["id_bitacora"], {"$exists": True, "$ne": None})
        self.assertEqual(filtro["$or"][0]["id_reporte"]["$regex"], re.escape("A.*"))
        self.assertEqual(projection, {"imagen_base64": 0})
        self.assertEqual(self.connection.fetch.call_args.args[1:], ("owner", ["own"]))
        self.assertEqual(result["next_cursor"], "b" * 24)
        self.assertEqual(result["data"], [{"id_reporte": "own", "latitud": 0.0, "longitud": -72.0}])

    async def test_detail_returns_404_for_missing_or_other_account(self):
        self.collection.find_one.return_value = None
        with self.assertRaises(_HttpError) as error:
            await self.scope["obtener_registro_consolidado"]("other", {"uid": "owner"})
        self.assertEqual(error.exception.status_code, 404)
        self.collection.find_one.assert_awaited_once_with(
            {"uid_usuario": "owner", "id_reporte": "other"}
        )
        self.pool.acquire.assert_not_called()

    async def test_historical_report_uses_mongo_creation_time(self):
        self.collection.find_one.return_value = {
            "_id": _ObjectId("a" * 24), "id_reporte": "own", "uid_usuario": "owner",
        }
        self.connection.fetch.return_value = []
        result = await self.scope["obtener_registro_consolidado"]("own", {"uid": "owner"})
        self.assertEqual(result["data"]["fecha_creacion"], "2026-11-23T12:00:00+00:00")
        self.assertNotIn("fecha_modificacion", result["data"])

    async def test_edit_records_modification_time_and_keeps_creation_time(self):
        self.collection.update_one = AsyncMock(return_value=SimpleNamespace(matched_count=1))
        with patch("urllib.request.urlopen"):
            await self.scope["actualizar_reporte"](
                "own", nombre_sitio="Nuevo sitio", usuario={"uid": "owner"},
            )
        query, update = self.collection.update_one.await_args.args
        self.assertEqual(query, {"id_reporte": "own", "uid_usuario": "owner"})
        changes = update["$set"]
        self.assertEqual(changes["nombre_sitio"], "Nuevo sitio")
        self.assertNotIn("fecha_creacion", changes)
        self.assertEqual(datetime.fromisoformat(changes["fecha_modificacion"]).tzinfo, timezone.utc)
