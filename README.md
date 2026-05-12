<div align="center">
  <h1>Sistema de Gestión de Gastos Comunes - Oracle PL/SQL</h1>
</div>

<hr>

### Objetivo del Proyecto
Este proyecto presenta una solución de backend desarrollada en Oracle Cloud (Autonomous Database) para automatizar el procesamiento de cobros,
multas y auditoría de gastos comunes en un entorno de administración de edificios.

Automatizar la identificación de gastos comunes con saldos atrasados, calcular multas dinámicas basadas en días de mora y generar reportes consolidados para la administración,
garantizando la integridad de los datos mediante reglas de negocio estrictas.

---

## Componentes Técnicos

### 1. Lógica de Negocio (Packages y Funciones)
* **PKG_CALCULO_MULTAS**: Un paquete que centraliza las funciones de cálculo. Incluye lógica para determinar los días de atraso  y la búsqueda del porcentaje de multa correspondiente en tablas.
* **Funciones Almacenadas**: Implementación de funciones para la obtención de datos transversales, como nombres de administradores y responsables de pago, optimizando las consultas del sistema.

### 2. Procesamiento Automatizado
* **SP_PROCESAR_PAGO_CERO**: Procedimiento principal que realiza la limpieza de datos, recorre los registros mediante cursores y ejecuta el motor de cálculos para insertar los resultados en la tabla final de cobranza.
* **Gestión de Errores**: Sistema de logs que utiliza transacciones autónomas para registrar cualquier incidencia técnica sin interrumpir el flujo del negocio.

### 3. Seguridad y Auditoría (Triggers)
* **Control de Horarios**: Restricción de operaciones DML (Insert, Update, Delete) para asegurar que las modificaciones en las tablas críticas se realicen solo en ventanas de tiempo autorizadas.
* **Auditoría Automática**: Registro automático de fechas de creación para cada fila insertada, permitiendo un seguimiento preciso de cuándo se generó cada cobro.

---

## Estructura de la Base de Datos
El sistema interactúa con las siguientes entidades principales:

| Entidad | Propósito |
| :--- | :--- |
| **GASTO_COMUN** | Origen de los datos de deuda. |
| **ADMINISTRADOR y EDIFICIO** | Información de contexto de la propiedad. |
| **MULTA_ATRASO** | Tabla de configuración con los tramos de multas. |
| **GASTO_COMUN_PAGO_CERO** | Tabla de salida con los cálculos finales. |
| **LOG_ERRORES** | Repositorio de incidencias técnicas. |

---

## Herramientas Utilizadas
* **Base de Datos**: Oracle Cloud Infrastructure (OCI) - Autonomous Database.
* **Entorno de Desarrollo**: SQL DEVELOPER.
* **Lenguaje**: PL/SQL (Procedural Language/Structured Query Language).

<img width="1825" height="395" alt="Captura de pantalla 2026-05-11 203425" src="https://github.com/user-attachments/assets/e392533e-2d25-41dd-9dd0-4cc1cc7332fc" />

<img width="1791" height="440" alt="Captura de pantalla 2026-05-11 203506" src="https://github.com/user-attachments/assets/c86bb58a-9b87-4bcc-8d5b-d4fa4e624452" />


