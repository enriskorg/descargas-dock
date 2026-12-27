<img src="icono/Descargas.png" width="96" alt="Icono: flecha de descarga blanca sobre fondo azul">

# Descargas Dock

Tus últimas descargas a un clic desde la barra de tareas de Windows, en un panel inspirado en las pilas del Dock de macOS.

*Your latest downloads, one click away on the Windows taskbar. The interface is in Spanish.*

- Muestra los 10 elementos más recientes de Descargas, con miniatura o icono.
- Un clic abre el archivo; arrastrarlo lo copia donde lo sueltes.
- Con el clic derecho puedes abrirlo, copiarlo o mostrarlo en su carpeta.
- Se adapta al tema claro u oscuro de Windows.
- No instala programas de terceros ni se conecta a internet.

## Requisitos

Windows 11 con Windows PowerShell 5.1, que ya viene incluido. El fondo translúcido necesita la versión 22H2 o posterior. En Windows 10 no se ha probado.

## Instalación

1. Descarga [`Descargas.ps1`](Descargas.ps1) con el botón **Download raw file**.
2. Haz clic derecho sobre el archivo y elige **Ejecutar con PowerShell**. No hacen falta permisos de administrador.
3. En el escritorio aparecerá «Descargas recientes». Haz clic derecho sobre él y elige **Mostrar más opciones > Anclar a la barra de tareas**.

Una vez anclado, puedes borrar el acceso directo del escritorio.

Es un script sin firmar, así que Windows puede mostrar un aviso, y en equipos gestionados por una organización puede estar bloqueado. Puedes leer el código antes de ejecutarlo: el bloque largo de texto que contiene es el icono, codificado en base64.

## Ajustes

Cambia estos valores al principio de `Descargas.ps1` y vuelve a ejecutarlo:

| Variable | Qué controla | Valor inicial |
|---|---|---|
| `$MaxArchivos` | Elementos que se muestran | 10 |
| `$Columnas` | Elementos por fila | 5 |
| `$TamIcono` | Tamaño de las miniaturas | 72 |

## Qué instala

- La carpeta `%LOCALAPPDATA%\DescargasDock`, con el script, el icono y una pequeña biblioteca compilada en tu equipo.
- Dos accesos directos «Descargas recientes», en el escritorio y en el menú Inicio.

## Desinstalación

Desancla el icono, borra los dos accesos directos y elimina la carpeta `%LOCALAPPDATA%\DescargasDock`.

## Limitaciones

Puede tardar alrededor de un segundo en abrirse, porque PowerShell arranca con cada clic.

## Licencia

[MIT](LICENSE): puedes usarla, modificarla y distribuirla, siempre que conserves el aviso de autoría.

---

Elaborada por Enrique Mesa · [enrisk.org](https://enrisk.org)

Proyecto independiente, sin relación con Apple ni con Microsoft.
