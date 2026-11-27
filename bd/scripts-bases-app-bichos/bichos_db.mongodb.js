// Ejecutar con mongosh. Crea las colecciones que usa el backend de App Bichos.
const bichos = db.getSiblingDB("bichos_db");

function asegurarColeccion(nombre) {
    if (bichos.getCollectionInfos({ name: nombre }).length > 0) {
        return;
    }
    try {
        bichos.createCollection(nombre);
    } catch (error) {
        if (error.code !== 48) { // NamespaceExists
            throw error;
        }
    }
}

// bitacoras: id_bitacora, uid_usuario, nombre, descripcion, fecha_creacion.
asegurarColeccion("bitacoras");

// reportes: id_reporte, uid_usuario, id_bitacora (puede ser null),
// bicho_ia, nombre_sitio, nombre_comun, descripcion, imagen_base64.
asegurarColeccion("reportes");

print("Colecciones listas en bichos_db: bitacoras, reportes");
