# op-agent

<p align="center"><img src="assets/logo.svg" width="96" alt="op-agent logo"></p>
<p align="center">
  <a href="https://github.com/efrageek/op-agent/actions/workflows/ci.yml"><img src="https://github.com/efrageek/op-agent/actions/workflows/ci.yml/badge.svg" alt="CI"></a>
  <a href="LICENSE"><img src="https://img.shields.io/github/license/efrageek/op-agent" alt="License: MIT"></a>
  <a href="https://github.com/efrageek/op-agent/releases"><img src="https://img.shields.io/github/v/release/efrageek/op-agent" alt="Release"></a>
</p>

[English](README.md)

Secretos de Service Account de 1Password para Claude Code, sin la app de escritorio, así que sigue funcionando por Remote Control. Los secretos de dev corren sin preguntar. Los de prod te preguntan antes, y la pregunta te llega al celular por Remote Control. Otro proyecto puede tener su propia bóveda, que corre sin preguntar, como dev.

[Cómo funciona](#cómo-funciona) · [Instalación](#instalación) · [Configuración](#configuración-una-vez) · [Uso](#uso) · [Límites](#qué-protege-y-qué-no)

## Cómo funciona

```mermaid
flowchart TD
  A[Llamada Bash de Claude] --> B[Hook del plugin]
  B -->|dev o una bóveda adicional| F[op-agent run]
  B -->|prod| C{Te pregunta}
  C -->|rechazas| X[Denegado]
  C -->|apruebas| D[Ticket en ~/.cache/op-agent]
  D --> E[El wrapper reclama el ticket con mv]
  E --> F
  F --> G[op run con el token de ~/.config/op-agent]
  G --> H[Tu comando]
```

El hook anula cualquier ticket sin usar cuando termina el comando. Estas son las dos bóvedas incluidas; puedes [agregar más](#más-bóvedas).

| | dev | prod |
|---|---|---|
| Comando | `op-agent run ...` | `op-agent --prod run ...` |
| Service Account | Solo ve la bóveda `claude-dev` | Otra distinta, que solo ve `claude-prod` |
| Antes de correr | Nada: corre sin preguntar | El plugin te pregunta, con las referencias `op://` y el comando |
| Ticket | Ninguno | Se deja cuando apruebas: un solo uso, válido 2 minutos. El wrapper rechaza `--prod` sin él, así que un script que llame a `op-agent --prod` por su cuenta falla en vez de saltarse la pregunta |

Los secretos solo entran al proceso. `op run` oculta sus valores en la salida, el wrapper solo acepta `run`, `ssh`, `ssh-window` y `ls`, bloquea `--no-masking` y le quita el token al proceso hijo.

> [!IMPORTANT]
> op-agent es un guardarraíl, no un sandbox. Los límites duros son el alcance, la expiración y el contenido de cada bóveda de Service Account. Mira [Qué protege y qué no](#qué-protege-y-qué-no).

## Requisitos

- Solo Linux.
- CLI de 1Password `op` en `/usr/bin/op`.
- bash y `jq`, en `/usr/bin/jq`. El wrapper llama a cada herramienta por ruta absoluta (`/usr/bin/uname`, `/usr/bin/mv`, …), así que necesita `/usr` unificado (lo normal en las distribuciones actuales).
- OpenSSH 9.6 o superior (para las funciones de ssh y el bloque `Match exec`).
- Una cuenta de 1Password que pueda crear Service Accounts.
- Claude Code. Probado con Claude Code 2.1.300.

## Instalación

En una sesión de Claude Code:

```
/plugin marketplace add efrageek/op-agent
/plugin install op-agent@op-agent
```

Mientras el plugin esté activo, su carpeta `bin/` está en el PATH del Bash de Claude. Para usar `op-agent` en tu propia terminal, clona el repo y crea un enlace simbólico. La ruta de la caché del plugin cambia con las actualizaciones, así que no enlaces a esa:

```bash
git clone https://github.com/efrageek/op-agent
ln -s "$PWD/op-agent/bin/op-agent" ~/.local/bin/op-agent
```

## Configuración (una vez)

Una Service Account no puede usar tus bóvedas personales ni compartidas, así que creas bóvedas nuevas que solo tú puedes abrir: los administradores no tienen acceso y tú eres el único Owner. Lo que se le da a una Service Account no se puede cambiar después, así que primero van las bóvedas.

Corre estos comandos tú, en tu propia terminal. Dentro de Claude Desktop (NoNewPrivs) el `op` normal no puede llegar a la app de escritorio: usa una terminal fuera de él, o [`scripts/op-host`](scripts/op-host).

1. Bóvedas privadas. Los nombres son fijos: `claude-dev` y `claude-prod` (para otro proyecto, mira [Más bóvedas](#más-bóvedas)).

   ```bash
   op vault create claude-dev --account <tu-cuenta>.1password.com --allow-admins-to-manage false
   op vault create claude-prod --account <tu-cuenta>.1password.com --allow-admins-to-manage false
   ```

2. Copia a esas bóvedas solo los secretos que Claude necesita.
3. Service Accounts de solo lectura y con expiración. El token va directo a su archivo y nunca aparece en pantalla:

   ```bash
   mkdir -m 700 -p ~/.config/op-agent ~/.cache/op-agent
   (umask 077; op service-account create claude-agent --account <tu-cuenta>.1password.com --vault claude-dev:read_items --expires-in 90d --raw > ~/.config/op-agent/dev.token)
   (umask 077; op service-account create claude-agent-prod --account <tu-cuenta>.1password.com --vault claude-prod:read_items --expires-in 90d --raw > ~/.config/op-agent/prod.token)
   ```

4. Dile a Claude cómo usarlo, en `~/.claude/CLAUDE.md`:

   ```markdown
   - Secretos: `op-agent ls` para ver qué hay y con qué comando se lee; luego `VAR='op://...' op-agent run -- <cmd>` (dev), `op-agent --profile <nombre> run -- <cmd>` (una bóveda adicional) o `op-agent --prod run -- <cmd>` (prod; me pregunta). Nunca leas ni imprimas valores.
   ```

### Más bóvedas

Para mantener separado otro proyecto, dale su propia bóveda y su propia Service Account. Un solo nombre une las tres partes: la bóveda `claude-<nombre>`, el archivo `<nombre>.token` y la opción `--profile <nombre>`. El nombre lleva minúsculas (a-z) y dígitos, con guiones simples entre ellos, nunca dos seguidos.

```bash
op vault create claude-example --account <tu-cuenta>.1password.com --allow-admins-to-manage false
(umask 077; op service-account create claude-agent-example --account <tu-cuenta>.1password.com --vault claude-example:read_items --expires-in 90d --raw > ~/.config/op-agent/example.token)
```

No hay nada más que registrar: `op-agent ls` muestra la bóveda nueva en cuanto tenga un ítem, y `run`, `ssh` y `ssh-window` la leen con `--profile`:

```bash
VAR='op://claude-example/Example API Key/credential' op-agent --profile example run -- npm test
```

- **Nunca pregunta.** Solo prod tiene aprobación, y solo con `--prod`. Cualquier otro perfil corre sin preguntar, como dev.
- **Un comando, una bóveda.** Cada comando usa un solo token, y ese token solo lee su bóveda, así que no puedes mezclar referencias de dos.
- **Puede estar en otra cuenta de 1Password.** Usa esa cuenta en los dos comandos.

## Uso

Para ver qué hay disponible, sin valores y con la referencia lista para copiar:

```bash
op-agent ls
```

`op-agent ls` usa todos los tokens que tengas, incluido el de prod, pero solo imprime nombres de ítems y de campos (los valores se quedan dentro de `jq`), así que no pregunta.

Usa la referencia directamente en el comando:

```bash
VAR='op://claude-dev/Example API Key/credential' op-agent run -- npm test
VAR='op://claude-prod/Example Deploy Key/credential' op-agent --prod run -- ./deploy.sh
```

O ponlas en un archivo de proyecto (solo referencias, nunca valores), que es lo más cómodo cuando son muchas:

```bash
op-agent run --env-file .env.dev -- npm test
op-agent --prod run --env-file .env.prod -- ./deploy.sh
```

### ssh

```bash
op-agent [--prod | --profile <nombre>] ssh [--key <ítem>] <host> [comando]
op-agent --prod ssh example-host 'echo ok'
```

- **Llave.** El ítem que se llama igual que el alias del host; con `--key <ítem>` eliges otro. Los títulos de ítem pueden usar letras, dígitos, espacios y `._()-`; para otros títulos usa el ID del ítem que muestra `op-agent ls`.
- **Host.** Un alias de ssh_config o un nombre de host simple (sin `usuario@` ni opciones antes). IP, usuario y demás opciones siguen saliendo del alias.
- **Qué hace.** Lee el campo `private key` del ítem primero en formato OpenSSH (para que funcionen los ítems SSH Key, incluidas las llaves generadas en 1Password) y, si esa lectura falla (por ejemplo un campo personalizado `private key`, o cualquier otro error de lectura), tal como está almacenada, y lo carga en un `ssh-agent` temporal (la llave pasa por una tubería, nunca por el entorno de un proceso) con `ssh-add -t 3600`, y obliga a ssh a usar ese agente aunque el alias de `~/.ssh/config` apunte al agente de 1Password. Si no, la app de escritorio pediría aprobación en la pantalla.
- **Salida.** La salida remota no se oculta: lo que el servidor imprima llega tal cual a la conversación.

### ssh-window

Para scripts y herramientas que hacen ssh por su cuenta:

```bash
op-agent --prod ssh-window example-host 120   # una aprobación, 1-120 minutos
ssh example-host uptime                       # ssh normal, sin aviso en tu pantalla
op-agent ssh-window --close                   # cierra todas las ventanas ahora
```

Lee la llave del host primero en formato OpenSSH (para que funcionen los ítems SSH Key, incluidas las llaves generadas en 1Password) y, si esa lectura falla (por ejemplo un campo personalizado `private key`, o cualquier otro error de lectura), tal como está almacenada, y la carga en un `ssh-agent` propio (`~/.ssh/op-agent-<host>.sock`) con `ssh-add -t`, así que la llave se borra al terminar el tiempo. El proceso del agente sigue residente pero vacío. Para que funcione, pon un bloque por host al principio de `~/.ssh/config` (OpenSSH 9.6 o superior):

```
Match host example-host exec "SSH_AUTH_SOCK=%d/.ssh/op-agent-example-host.sock /usr/bin/ssh-add -l >/dev/null 2>&1"
  IdentityAgent %d/.ssh/op-agent-example-host.sock
```

Con ese bloque, ssh elige su agente en cada conexión:

```mermaid
flowchart LR
  S[ssh example-host] --> Q{¿Hay una llave en el agente de op-agent?}
  Q -->|sí| K[ssh usa esa llave]
  Q -->|no, vacío o sin arrancar| O[ssh vuelve por sí solo a tu agente de siempre, como 1Password]
```

### Fuera de Claude Code

Cron, otros agentes y CI no pasan por el hook, así que nada pregunta y no existe ticket. `--prod` falla cerrado ahí (exit 3); dev y las bóvedas adicionales funcionan. Si un trabajo así necesita ssh, abre antes una `ssh-window` desde Claude.

### Códigos de salida

| Código | Significado |
|---|---|
| `1` | `op-agent ls` no pudo listar ninguna bóveda (token vencido, o solo archivos de token que omite) |
| `2` | Error de uso, o el archivo de token falta o está vacío (`ls` omite los vacíos) |
| `3` | `--prod` sin ticket de aprobación |
| `4` | No se pudo cargar la llave ssh |

## Qué protege y qué no

op-agent es un guardarraíl, no un sandbox. La aprobación de prod frena errores y agentes que no intentan saltársela. Claude corre como tu usuario, así que todo lo que pueda ejecutar como ese usuario también puede llegar a los archivos de token. Los límites duros son el alcance, la expiración y el contenido de cada bóveda de Service Account.

```mermaid
flowchart TD
  A[Claude, corriendo como tu usuario] --> G
  subgraph G[Guardarraíles: frenan errores]
    P[Bloqueo de las rutas de los tokens y del ticket]
    Q[Aprobación de prod y ticket de un solo uso]
    M[Ocultamiento de los valores en la salida]
  end
  G -.->|un agente decidido puede saltárselos| H
  subgraph H[Límite duro]
    S[Alcance, expiración y contenido de cada bóveda de Service Account]
  end
```

**El límite duro**

- **La barrera real es el alcance de cada token.** Aunque Claude se equivocara, el token de dev no puede leer prod. Mantén `claude-prod` mínima y de solo lectura, usa tokens que expiran y rótalos.

**El plugin: bloqueo de rutas y aprobación de prod**

- **El plugin protege de errores, no de un agente decidido a saltárselo.** El plugin bloquea las rutas literales de los tokens y del ticket, pero un comando indirecto (`grep -r ~/.config`, `tar ~/.config`) puede llegar a ellos. Ese bloqueo es una ayuda, no una barrera.
- **El ticket no está atado al comando aprobado.** Otro proceso tuyo puede consumirlo dentro de 120 segundos, y los hijos del comando aprobado pueden usarlo.
- **Cada uso de prod pregunta, y recibe un solo ticket.** Un comando aprobado gasta su ticket en la primera llamada a `--prod`. Si un script necesita prod varias veces, envuélvelo entero en una sola llamada: `op-agent --prod run --env-file .env.prod -- ./deploy.sh`. Los comandos prod en paralelo no se coordinan.
- **Las herramientas fuera de Bash** no pasan por el hook del ticket. Prod falla cerrado ahí.
- **Las referencias que muestra la pregunta** se leen relativas a la carpeta de la sesión. Si el comando hace `cd`, puede que no coincidan.

**Dev y bóvedas adicionales**

- **Sus secretos nunca preguntan**, salvo que el texto del comando contenga `--prod` (`--production` también cuenta): el hook lo toma por una llamada de prod. Un valor transformado (base64, etc.) de uno de ellos podría llegar a la conversación. Mantén estas bóvedas con secretos que puedas perder.
- **Una bóveda por proyecto separa los secretos, no las sesiones.** Cualquier sesión de Claude puede usar cualquier perfil, y `op-agent ls` le muestra los nombres de ítems y campos de todas las bóvedas.
- **`ssh` y `ssh-window` sin `--prod` usan la bóveda dev**, o la que indique `--profile`, sin aprobación.

**El ocultamiento y el token**

- **Ocultar valores tiene límites.** `op run` oculta los valores exactos, pero no un valor transformado (`base64`, cortado en partes) ni uno que el proceso escriba en un archivo que Claude lea después. Lee el comando antes de aprobar.
- **`op-agent run` le quita el token solo al comando que va después de `--`.** Si una opción de `op run` hace que el propio `op` lance otro programa, ese programa no queda cubierto.
- **Bajo NoNewPrivs (Claude Desktop)** el entorno (`/proc/<pid>/environ`) del proceso `op` en ejecución es legible por el mismo usuario mientras corre, incluidos los hijos del comando aprobado.

**Llaves ssh**

- **Durante una ssh-window**, cualquier proceso tuyo puede usar la llave contra cualquier host durante toda la ventana. Durante un `op-agent ssh` normal, el agente temporal también lo puede usar cualquier proceso tuyo hasta que termina el comando.

## Rotación y revocación

- Los tokens expiran (se sugieren 90 días). `op-agent ls` avisa qué perfil falla (`<perfil> listing failed`).
- Las copias de ítems en las bóvedas claude no siguen las rotaciones de los originales: vuelve a copiarlas.
- En Ubuntu, para que un volcado de memoria no contenga el token, excluye `/usr/bin/op` de apport (corre esto tú, con sudo):

  ```bash
  echo /usr/bin/op | sudo tee /etc/apport/report-ignore/op-agent
  ```

## Desarrollo y pruebas

```bash
bash tests/wrapper.sh      # usa un `op` falso, sin red
claude plugin test .       # el hook
```

Antes de cambiar algo, lee [AGENTS.md](AGENTS.md) (en inglés).

## Licencia

MIT. Ver [LICENSE](LICENSE).

## Aviso

op-agent es un proyecto independiente y no oficial. No está afiliado a 1Password ni a Anthropic, ni cuenta con su respaldo o patrocinio. 1Password es una marca de su titular; Claude y Claude Code son marcas de Anthropic, PBC.
