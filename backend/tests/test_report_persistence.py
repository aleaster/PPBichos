"""Exercise persistence without initializing Firebase, YOLO or live databases."""
import ast
import base64
import hashlib
import re
import uuid
from datetime import datetime, timezone
import unittest
from pathlib import Path
from types import SimpleNamespace
from unittest.mock import AsyncMock, Mock


class ReportPersistenceTests(unittest.IsolatedAsyncioTestCase):
    def setUp(self):
        source = Path(__file__).resolve().parents[1] / 'Main.py'
        tree = ast.parse(source.read_text(encoding='utf-8'))
        helper = next(node for node in tree.body
                      if isinstance(node, ast.AsyncFunctionDef)
                      and node.name == '_guardar_reporte')
        self.reports = SimpleNamespace(
            find_one=AsyncMock(return_value=None), insert_one=AsyncMock(),
            delete_one=AsyncMock(),
        )
        self.conn = SimpleNamespace(fetchval=AsyncMock(return_value=None), execute=AsyncMock())
        self.tasks = SimpleNamespace(add_task=Mock())
        self.image = SimpleNamespace(read=AsyncMock(return_value=b'photo'))
        self.namespace = {
            'mongo_client': SimpleNamespace(bichos_db=SimpleNamespace(reportes=self.reports)),
            'base64': base64,
            'datetime': datetime,
            'timezone': timezone,
            'procesar_ia_segundo_plano': Mock(),
        }
        exec(compile(ast.Module(body=[helper], type_ignores=[]), str(source), 'exec'), self.namespace)

    async def save(self, date=None):
        return await self.namespace['_guardar_reporte'](
            self.conn, self.tasks, 'reporte_stable', 1.0, 2.0, 3.0,
            'soleado', 'sitio', 'nombre', 'descripcion', self.image, None,
            {'uid': 'owner'}, date,
        )

    async def test_new_report_writes_both_databases_before_acknowledging(self):
        result = await self.save()
        self.assertTrue(result['exito'])
        self.reports.insert_one.assert_awaited_once()
        date = self.reports.insert_one.await_args.args[0]['fecha_creacion']
        self.assertEqual(datetime.fromisoformat(date).tzinfo, timezone.utc)
        self.conn.execute.assert_awaited_once()
        self.tasks.add_task.assert_called_once()

    async def test_offline_report_keeps_original_date_in_utc(self):
        date = datetime.fromisoformat('2026-11-23T22:30:00-05:00')
        await self.save(date)
        self.assertEqual(
            self.reports.insert_one.await_args.args[0]['fecha_creacion'],
            '2026-11-24T03:30:00+00:00',
        )

    async def test_lost_response_retry_does_not_insert_again(self):
        self.reports.find_one.return_value = {
            'id_reporte': 'reporte_stable', 'bicho_ia': 'identificado',
        }
        self.conn.fetchval.return_value = 'reporte_stable'
        result = await self.save()
        self.assertTrue(result['exito'])
        self.reports.insert_one.assert_not_awaited()
        self.conn.execute.assert_not_awaited()
        self.image.read.assert_not_awaited()

    async def test_recovers_mongo_write_without_sql_commit(self):
        self.reports.find_one.return_value = {'id_reporte': 'reporte_stable'}
        await self.save()
        self.reports.delete_one.assert_awaited_once()
        self.reports.insert_one.assert_awaited_once()
        self.conn.execute.assert_awaited_once()


class NotebookPersistenceTests(unittest.IsolatedAsyncioTestCase):
    async def test_retried_notebook_creation_is_atomic_and_scoped_to_owner(self):
        source = Path(__file__).resolve().parents[1] / 'Main.py'
        tree = ast.parse(source.read_text(encoding='utf-8'))
        create = next(node for node in tree.body
                      if isinstance(node, ast.AsyncFunctionDef)
                      and node.name == 'crear_bitacora')
        create.decorator_list = []
        create.args.defaults = []
        for arg in create.args.args:
            arg.annotation = None
        documents = {}

        async def upsert(query, update, upsert):
            self.assertTrue(upsert)
            documents.setdefault(query['_id'], update['$setOnInsert'])

        notebooks = SimpleNamespace(update_one=AsyncMock(side_effect=upsert))
        namespace = {
            'mongo_client': SimpleNamespace(bichos_db=SimpleNamespace(bitacoras=notebooks)),
            'hashlib': hashlib, 're': re, 'uuid': uuid, 'datetime': datetime,
        }
        exec(compile(ast.Module(body=[create], type_ignores=[]), str(source), 'exec'), namespace)
        first = await namespace['crear_bitacora']('Bosque', 'Notas', 'a' * 48, {'uid': 'owner'})
        retry = await namespace['crear_bitacora']('Bosque', 'Notas', 'a' * 48, {'uid': 'owner'})
        self.assertEqual(first['id_bitacora'], retry['id_bitacora'])
        self.assertEqual(len(documents), 1)
        other = await namespace['crear_bitacora']('Bosque', 'Notas', 'a' * 48, {'uid': 'another'})
        self.assertNotEqual(first['id_bitacora'], other['id_bitacora'])
        self.assertEqual(len(documents), 2)


if __name__ == '__main__':
    unittest.main()
