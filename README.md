# PocketAgent Termux

Agente de IA local, ejecutable y offline por defecto para **Termux en Android ARM64 sin root**. Usa `llama.cpp` compilado en el propio dispositivo, Qwen2.5-7B como modelo principal, Qwen2.5-1.5B para consolidación, Nomic v1.5 para embeddings y Qwen2-VL-2B para imágenes bajo demanda.

> **Importante:** el repositorio está completo a nivel de código e instalador, pero los GGUF no se incluyen en el ZIP: ocupan varios GB y cada usuario debe descargarlos desde sus repositorios originales. Tampoco puedo compilar aquí un binario Android/ARM64; `scripts/build-llama.sh` hace esa compilación directamente en Termux.

## Límites de hardware que no se pueden ocultar

- **No existe swap de 4 GB configurable de forma fiable sin root.** `swapon` requiere privilegios del kernel que una aplicación Termux normal no tiene. Este proyecto no finge crear swap: usa `MemAvailable`, limita contexto/batch y descarga el servidor antes de que la RAM libre caiga por debajo del umbral. Android puede ejecutar su OOM killer sin aviso, por lo que no se puede garantizar cero cierres.
- El Qwen2.5-7B Q4_K_M ocupa aproximadamente **4.68 GB** y viene en dos shards. El límite de 5.5 GiB para pesos + inferencia deja poco margen para KV cache y Android. La configuración inicial usa contexto 4096, batch 128 y un único slot; si el modelo no arranca con estabilidad, reduce manualmente `runtime.context` a 3072 o 2048. La ejecución real depende de RAM disponible del sistema, firmware y otras apps.
- Los cuatro grupos de archivos suman aproximadamente 8.2 GB: principal 4.68 GB, 1.5B 1.12 GB, embeddings 84 MB y visión 986 MB + proyector 1.33 GB. **No descargues `all` en un teléfono con poco almacenamiento.** Descarga únicamente lo que vayas a usar.
- Una microSD o almacenamiento compartido puede tener latencia alta o restricciones de `mmap`. Para el modelo activo se recomienda almacenamiento interno privado; `POCKETAGENT_MODELS_DIR` permite mover los GGUF si falta espacio, pero el rendimiento dependerá del sistema de archivos.
- El modelo de embeddings es pequeño (84 MB) y puede quedarse cargado junto al modelo de generación. El supervisor garantiza que solo un modelo de generación grande (main/fast/vision) está activo a la vez.

## Modelos fijados

| Rol | Modelo | Archivo(s) |
|---|---|---|
| Razonamiento | Qwen2.5-7B-Instruct GGUF Q4_K_M | `qwen2.5-7b-instruct-q4_k_m-00001-of-00002.gguf` + `...00002-of-00002.gguf` |
| Rápido / consolidación | Qwen2.5-1.5B-Instruct GGUF Q4_K_M | `qwen2.5-1.5b-instruct-q4_k_m.gguf` |
| Embeddings | nomic-embed-text-v1.5 GGUF Q4_K_M | `nomic-embed-text-v1.5.Q4_K_M.gguf` |
| Visión | Qwen2-VL-2B GGUF Q4_K_M | `Qwen2-VL-2B-Instruct-Q4_K_M.gguf` + `mmproj-Qwen2-VL-2B-Instruct-f16.gguf` |

Los pesos están alojados por sus autores/organizadores en Hugging Face. Consulta los repositorios originales y sus licencias antes de redistribuirlos:

- [Qwen2.5-7B-Instruct-GGUF](https://huggingface.co/Qwen/Qwen2.5-7B-Instruct-GGUF)
- [Qwen2.5-1.5B-Instruct-GGUF](https://huggingface.co/Qwen/Qwen2.5-1.5B-Instruct-GGUF)
- [nomic-embed-text-v1.5-GGUF](https://huggingface.co/nomic-ai/nomic-embed-text-v1.5-GGUF)
- [Qwen2-VL-2B-Instruct-GGUF](https://huggingface.co/ggml-org/Qwen2-VL-2B-Instruct-GGUF)

## Instalación en Termux

Instala Termux desde una fuente mantenida por el proyecto Termux y abre la terminal. El teléfono debe ser ARM64 (`aarch64`). Asegúrate de tener conexión y varios GB libres para compilar llama.cpp.

Copia/descomprime esta carpeta en Termux, entra en ella y ejecuta:

```bash
cd pocketagent-termux
bash install.sh
```

Este ZIP no está publicado automáticamente en GitHub; por tanto, no se proporciona una URL ficticia de `git clone`.

El instalador instala paquetes Termux, crea un entorno Python, instala el comando `pocketagent`, compila e instala `llama-server` y sus bibliotecas con `GGML_NATIVE=ON` y `-march=native`, limpia el árbol de compilación por defecto para recuperar almacenamiento (desactívalo con `CLEAN_LLAMA_BUILD=0`; usa `CLEAN_LLAMA_SOURCE=1` para borrar también el clon del código fuente) e intenta compilar `sqlite-vec`. En equipos con poca RAM, compila con `BUILD_JOBS=1 bash install.sh`. No descarga GGUF automáticamente.

Verifica:

```bash
pocketagent doctor
```

### Descargar modelos por separado

```bash
pocketagent models fetch main       # aprox. 4.68 GB, dos shards
pocketagent models fetch fast       # aprox. 1.12 GB
pocketagent models fetch embedding  # aprox. 84 MB
pocketagent models fetch vision     # aprox. 2.32 GB, modelo + mmproj
pocketagent models list
```

Las descargas usan `curl -C -` y conservan archivos `.part` para reanudar una transferencia interrumpida. `all` existe, pero no es recomendable en dispositivos con almacenamiento escaso.

Si tu almacenamiento interno es limitado, puedes usar almacenamiento compartido. Primero autoriza el acceso desde Termux y configura el directorio antes de descargar y también al ejecutar PocketAgent:

```bash
termux-setup-storage
mkdir -p "$HOME/storage/shared/AI/models"
export POCKETAGENT_MODELS_DIR="$HOME/storage/shared/AI/models"
pocketagent models fetch main
```

Para hacerlo persistente, agrega esa variable a `~/.bashrc`. La ruta compartida puede ser más lenta para `mmap`; prueba `pocketagent doctor` y una carga real antes de depender de ella.

## Primer arranque

```bash
pocketagent doctor
pocketagent chat
```

Consulta puntual:

```bash
pocketagent ask "Resume el concepto de memoria episódica"
```

Tarea autónoma con presupuesto:

```bash
pocketagent task "Revisa los archivos de notas del sandbox y genera un resumen en resumen.txt" --steps 8 --tokens 2600
```

Toda escritura en archivo exige confirmación interactiva y se limita al sandbox `POCKETAGENT_HOME`; para reemplazar un archivo existente el agente debe pedir `overwrite=true`. La API en modo servidor no puede confirmar operaciones destructivas y las deniega.

## API local + SSE

```bash
pocketagent serve --port 8088
```

Escucha exclusivamente en `127.0.0.1`. No se expone en la LAN ni añade CORS. Endpoints:

- `GET /health`
- `GET /v1/status`
- `POST /v1/chat/completions` (cuerpo compatible con el subconjunto básico OpenAI; `stream: true` produce SSE)
- `POST /v1/task` (`goal`, `max_steps`, `token_budget`)
- `POST /v1/memory/search` (`query`, `top_k`)

Ejemplo:

```bash
curl -N http://127.0.0.1:8088/v1/chat/completions \
  -H 'Content-Type: application/json' \
  -d '{"stream":true,"messages":[{"role":"user","content":"Hola, ¿qué puedes hacer offline?"}]}'
```

## Memoria y recuperación

SQLite es la fuente única de estado. Migraciones en `pocketagent/db.py` crean:

- `memory_items` más vistas `working_memory`, `episodic_memory`, `semantic_memory` y `procedural_memory`.
- `memory_fts` con FTS5 y triggers de sincronización.
- `memory_vec` con sqlite-vec cuando la extensión se puede cargar; si el binario nativo no compila en un Android concreto, el embedding se conserva como float32 BLOB en SQLite y se hace búsqueda coseno local.
- `conversation_messages`, `sessions`, `tasks`, `decision_log` y `kv`.

Recuperación combina similitud vectorial, FTS5, confianza y recencia. Nomic recibe los prefijos requeridos `search_document:` y `search_query:`. Un hilo de consolidación revisa memoria de trabajo antigua con Qwen2.5-1.5B y promueve resúmenes/hechos/procedimientos a sus capas correspondientes.

## Herramientas y seguridad

Registro de herramientas declarativo con validación de tipos, required, enum y límites. Herramientas incluidas:

- `datetime.now`, `calculator.eval`, `memory.search`.
- `files.read`, `files.write`, `files.list` con sandbox de rutas; `overwrite=true` exige confirmación interactiva.
- `shell.run` con allowlist de comandos, argv sin shell, sin tuberías ni redirecciones.
- `http.get`, desactivado por defecto; requiere HTTPS y host permitido.
- `python.run`, desactivado por defecto; ejecuta proceso aislado con timeout/rlimits, **no es una frontera de seguridad fuerte**.
- `image.describe`, llama Qwen2-VL al detectar petición de imagen, y al terminar descarga el servidor VLM y restaura el modelo anterior.

Los datos obtenidos de herramientas se tratan como datos no confiables. No se habilitan operaciones remotas, shell arbitrario, ni Python por defecto. El servidor local no tiene autenticación: no lo enlaces a `0.0.0.0` ni lo expongas mediante túneles.

## termux-api opcional

Instala el paquete Termux:

```bash
pkg install termux-api
```

También se necesita la aplicación Android complementaria Termux:API compatible con la fuente de instalación de Termux. Comandos expuestos por PocketAgent:

```bash
pocketagent voice listen
pocketagent voice speak "Hola desde PocketAgent"
pocketagent voice notify "PocketAgent" "Tarea terminada"
```

La disponibilidad y permisos dependen de la app complementaria instalada; el núcleo no exige termux-api.

## Swap, RAM y OOM

No se crea un archivo swap. Sin root, Android no permite activar `swapon` desde Termux ordinario. El monitor observa `/proc/meminfo` (`MemAvailable`) y termina `llama-server` si cae por debajo de `runtime.low_memory_stop_mb` (650 MiB por defecto). Antes de arrancar, verifica el tamaño de los GGUF contra `runtime.memory_budget_mb` (5632 MiB) y exige un mínimo de RAM libre. `mmap` se deja activado por defecto en llama.cpp.

Esto es una política preventiva, no un mecanismo que pueda garantizar que el kernel no mate el proceso ni un aislamiento de memoria del sistema. Para aumentar estabilidad, cierra otras apps, evita multitarea durante inferencia y ajusta `runtime.context` a 3072 o 2048 si el 7B no carga.

## Pruebas

En Termux o Python 3.11+:

```bash
python -m unittest discover -s tests -v
```

Las pruebas cubren migraciones, FTS5, deduplicación, recuperación sin modelo, validación de herramientas, sandbox de archivos, cálculo seguro y parsing JSON del agente. Las pruebas no descargan GGUF ni pretenden simular rendimiento Android; la integración real debe probarse después de compilar llama.cpp y descargar los pesos.

## Estructura

```text
pocketagent/
  agent.py              bucle percibir-planificar-actuar-verificar-responder
  backend.py            supervisor exclusivo llama.cpp + memoria guard
  config.py             configuración TOML y rutas
  consolidator.py       memoria periódica Qwen 1.5B
  db.py                 migraciones SQLite, FTS5 y sqlite-vec
  embeddings.py         Nomic endpoint OpenAI-compatible
  http_server.py        loopback + SSE
  memory.py             cuatro capas, dedupe y recuperación híbrida
  memory_guard.py       presión de RAM
  tools/registry.py     herramientas declarativas y sandbox
scripts/
  build-llama.sh
  build-sqlite-vec.sh
  download-models.sh
```

## Desarrollo y limitaciones

- Backend inicial único: llama.cpp local; no hay proveedor remoto.
- `llama-server` toma la plantilla de chat incluida en los metadatos GGUF y se ejecuta con `--jinja`. `mmap` permanece habilitado por defecto.
- La descarga de modelos requiere red, pero después el runtime no usa red salvo que `tools.allow_http=true` y el host esté en allowlist.
- La compilación de `sqlite-vec` depende del estado del repositorio upstream y de la versión SQLite del dispositivo. El fallback preserva funcionalidad semántica local, pero no es la extensión `sqlite-vec`.
- No se afirma que el agente esté probado en todos los dispositivos Android: hay diferencias de kernel, thermal throttling, Android LMK y almacenamiento. Ejecuta `doctor` y pruebas reales en tu dispositivo.
