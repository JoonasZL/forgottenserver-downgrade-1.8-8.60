#!/usr/bin/env bash
set -Eeuo pipefail

# Corrige:
#   IOLoginData::preloadPlayer] Account Manager has Group ID 1 which doesn't exist
#
# Projeto: /home/baiak
# Banco: lido automaticamente do config.lua
#
# Uso:
#   chmod +x corrigir_grupos_account_manager.sh
#   sudo ./corrigir_grupos_account_manager.sh
#
# Para também definir um personagem específico como GOD (grupo 6):
#   sudo GOD_NAME="Nome Do Seu God" ./corrigir_grupos_account_manager.sh

BASE="${BASE:-/home/baiak}"
CONFIG="${CONFIG:-$BASE/config.lua}"
GROUPS="${GROUPS:-$BASE/data/XML/groups.xml}"
GOD_NAME="${GOD_NAME:-}"
STAMP="$(date +%Y%m%d_%H%M%S)"
TMP_ENV=""
MYSQL_CNF=""

ok()   { printf '\033[1;32m[OK]\033[0m %s\n' "$*"; }
info() { printf '\033[1;36m[INFO]\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m[AVISO]\033[0m %s\n' "$*"; }
fail() { printf '\033[1;31m[ERRO]\033[0m %s\n' "$*" >&2; exit 1; }

cleanup() {
    [[ -n "${TMP_ENV:-}" && -f "$TMP_ENV" ]] && rm -f -- "$TMP_ENV"
    [[ -n "${MYSQL_CNF:-}" && -f "$MYSQL_CNF" ]] && rm -f -- "$MYSQL_CNF"
}
trap cleanup EXIT

[[ "$EUID" -eq 0 ]] || fail "Execute com sudo."
[[ -d "$BASE" ]] || fail "Pasta não encontrada: $BASE"
[[ -f "$CONFIG" ]] || fail "Arquivo não encontrado: $CONFIG"
[[ -f "$GROUPS" ]] || fail "Arquivo não encontrado: $GROUPS"

info "Parando o processo tfs para recarregar os grupos..."
pkill -x tfs 2>/dev/null || true
sleep 1

BACKUP="$GROUPS.backup_$STAMP"
cp -a -- "$GROUPS" "$BACKUP"
ok "Backup criado: $BACKUP"

info "Validando e corrigindo data/XML/groups.xml..."

export GROUPS_FILE="$GROUPS"

python3 <<'PY'
import os
import sys
import xml.etree.ElementTree as ET
from pathlib import Path

path = Path(os.environ["GROUPS_FILE"])

GOD_XML = """
<group id="6" name="god" access="1" maxdepotitems="0" maxvipentries="200">
  <flags>
    <flag cannotusecombat="0" />
    <flag cannotattackplayer="1" />
    <flag cannotattackmonster="0" />
    <flag cannotbeattacked="1" />
    <flag canconvinceall="1" />
    <flag cansummonall="1" />
    <flag canillusionall="1" />
    <flag cansenseinvisibility="1" />
    <flag ignoredbymonsters="1" />
    <flag notgaininfight="1" />
    <flag hasinfinitemana="1" />
    <flag hasinfinitesoul="1" />
    <flag hasnoexhaustion="1" />
    <flag cannotusespells="0" />
    <flag cannotpickupitem="0" />
    <flag canalwayslogin="1" />
    <flag canbroadcast="1" />
    <flag canedithouses="1" />
    <flag cannotbebanned="1" />
    <flag cannotbepushed="1" />
    <flag hasinfinitecapacity="1" />
    <flag canpushallcreatures="1" />
    <flag cantalkredprivate="1" />
    <flag cantalkredchannel="1" />
    <flag talkorangehelpchannel="1" />
    <flag notgainexperience="1" />
    <flag notgainmana="1" />
    <flag notgainhealth="1" />
    <flag notgainskill="1" />
    <flag setmaxspeed="1" />
    <flag specialvip="1" />
    <flag notgenerateloot="0" />
    <flag ignoreprotectionzone="1" />
    <flag ignorespellcheck="1" />
    <flag ignoreweaponcheck="1" />
    <flag cannotbemuted="1" />
    <flag isalwayspremium="1" />
    <flag ignoreyellcheck="1" />
    <flag ignoresendprivatecheck="1" />
    <flag canthrowfar="1" />
  </flags>
</group>
"""

FULL_XML = """<?xml version="1.0" encoding="UTF-8"?>
<groups>
  <group id="1" name="player" access="0" maxdepotitems="0" maxvipentries="0" />

  <group id="2" name="tutor" access="0" maxdepotitems="0" maxvipentries="0">
    <flags>
      <flag talkorangehelpchannel="1" />
      <flag cannotbemuted="1" />
    </flags>
  </group>

  <group id="3" name="senior tutor" access="0" maxdepotitems="0" maxvipentries="0">
    <flags>
      <flag talkorangehelpchannel="1" />
      <flag cantalkredprivate="1" />
      <flag cantalkredchannel="1" />
      <flag cannotbemuted="1" />
    </flags>
  </group>

  <group id="4" name="gamemaster" access="1" maxdepotitems="0" maxvipentries="200">
    <flags>
      <flag cannotusecombat="1" />
      <flag cannotattackplayer="1" />
      <flag cannotattackmonster="1" />
      <flag cannotbeattacked="1" />
      <flag canconvinceall="0" />
      <flag cansummonall="0" />
      <flag canillusionall="1" />
      <flag cansenseinvisibility="1" />
      <flag ignoredbymonsters="1" />
      <flag notgaininfight="1" />
      <flag hasinfinitemana="0" />
      <flag hasinfinitesoul="0" />
      <flag hasnoexhaustion="1" />
      <flag cannotusespells="1" />
      <flag cannotpickupitem="1" />
      <flag canalwayslogin="1" />
      <flag canbroadcast="1" />
      <flag canedithouses="0" />
      <flag cannotbebanned="1" />
      <flag cannotbepushed="1" />
      <flag hasinfinitecapacity="1" />
      <flag canpushallcreatures="1" />
      <flag cantalkredprivate="1" />
      <flag cantalkredchannel="1" />
      <flag talkorangehelpchannel="1" />
      <flag notgainexperience="1" />
      <flag notgainmana="1" />
      <flag notgainhealth="1" />
      <flag notgainskill="1" />
      <flag setmaxspeed="1" />
      <flag specialvip="1" />
      <flag notgenerateloot="1" />
      <flag ignoreprotectionzone="1" />
      <flag ignorespellcheck="1" />
      <flag ignoreweaponcheck="1" />
      <flag cannotbemuted="1" />
      <flag isalwayspremium="1" />
      <flag ignoreyellcheck="1" />
      <flag ignoresendprivatecheck="1" />
    </flags>
  </group>

  <group id="5" name="community manager" access="1" maxdepotitems="0" maxvipentries="200">
    <flags>
      <flag cannotusecombat="0" />
      <flag cannotattackplayer="1" />
      <flag cannotattackmonster="0" />
      <flag cannotbeattacked="1" />
      <flag canconvinceall="1" />
      <flag cansummonall="1" />
      <flag canillusionall="1" />
      <flag cansenseinvisibility="1" />
      <flag ignoredbymonsters="1" />
      <flag notgaininfight="1" />
      <flag hasinfinitemana="1" />
      <flag hasinfinitesoul="1" />
      <flag hasnoexhaustion="1" />
      <flag cannotusespells="0" />
      <flag cannotpickupitem="0" />
      <flag canalwayslogin="1" />
      <flag canbroadcast="1" />
      <flag canedithouses="0" />
      <flag cannotbebanned="1" />
      <flag cannotbepushed="1" />
      <flag hasinfinitecapacity="1" />
      <flag canpushallcreatures="1" />
      <flag cantalkredprivate="1" />
      <flag cantalkredchannel="1" />
      <flag talkorangehelpchannel="1" />
      <flag notgainexperience="1" />
      <flag notgainmana="1" />
      <flag notgainhealth="1" />
      <flag notgainskill="1" />
      <flag setmaxspeed="1" />
      <flag specialvip="1" />
      <flag notgenerateloot="1" />
      <flag ignoreprotectionzone="1" />
      <flag ignorespellcheck="1" />
      <flag ignoreweaponcheck="1" />
      <flag cannotbemuted="1" />
      <flag isalwayspremium="1" />
      <flag ignoreyellcheck="1" />
      <flag ignoresendprivatecheck="1" />
    </flags>
  </group>

  <group id="6" name="god" access="1" maxdepotitems="0" maxvipentries="200">
    <flags>
      <flag cannotusecombat="0" />
      <flag cannotattackplayer="1" />
      <flag cannotattackmonster="0" />
      <flag cannotbeattacked="1" />
      <flag canconvinceall="1" />
      <flag cansummonall="1" />
      <flag canillusionall="1" />
      <flag cansenseinvisibility="1" />
      <flag ignoredbymonsters="1" />
      <flag notgaininfight="1" />
      <flag hasinfinitemana="1" />
      <flag hasinfinitesoul="1" />
      <flag hasnoexhaustion="1" />
      <flag cannotusespells="0" />
      <flag cannotpickupitem="0" />
      <flag canalwayslogin="1" />
      <flag canbroadcast="1" />
      <flag canedithouses="1" />
      <flag cannotbebanned="1" />
      <flag cannotbepushed="1" />
      <flag hasinfinitecapacity="1" />
      <flag canpushallcreatures="1" />
      <flag cantalkredprivate="1" />
      <flag cantalkredchannel="1" />
      <flag talkorangehelpchannel="1" />
      <flag notgainexperience="1" />
      <flag notgainmana="1" />
      <flag notgainhealth="1" />
      <flag notgainskill="1" />
      <flag setmaxspeed="1" />
      <flag specialvip="1" />
      <flag notgenerateloot="0" />
      <flag ignoreprotectionzone="1" />
      <flag ignorespellcheck="1" />
      <flag ignoreweaponcheck="1" />
      <flag cannotbemuted="1" />
      <flag isalwayspremium="1" />
      <flag ignoreyellcheck="1" />
      <flag ignoresendprivatecheck="1" />
      <flag canthrowfar="1" />
    </flags>
  </group>
</groups>
"""

try:
    tree = ET.parse(path)
    root = tree.getroot()

    if root.tag != "groups":
        raise ET.ParseError(f"raiz inválida: {root.tag}")

    ids = {group.get("id") for group in root.findall("group")}
    changed = False

    if "1" not in ids:
        player = ET.Element(
            "group",
            {
                "id": "1",
                "name": "player",
                "access": "0",
                "maxdepotitems": "0",
                "maxvipentries": "0",
            },
        )
        root.insert(0, player)
        changed = True
        print("Grupo 1 adicionado.")

    if "6" not in ids:
        root.append(ET.fromstring(GOD_XML))
        changed = True
        print("Grupo 6 adicionado.")

    if changed:
        try:
            ET.indent(tree, space="  ")
        except AttributeError:
            pass
        tree.write(path, encoding="UTF-8", xml_declaration=True)
    else:
        print("Grupos 1 e 6 já estavam presentes.")

except (ET.ParseError, OSError) as exc:
    print(f"groups.xml inválido ({exc}). Restaurando estrutura oficial completa.")
    path.write_text(FULL_XML, encoding="utf-8", newline="\n")

# Validação final e detecção de IDs duplicados
tree = ET.parse(path)
root = tree.getroot()
ids = [group.get("id") for group in root.findall("group")]

missing = [required for required in ("1", "6") if required not in ids]
duplicates = sorted({gid for gid in ids if ids.count(gid) > 1})

if missing:
    print(f"ERRO: faltam grupos: {', '.join(missing)}", file=sys.stderr)
    sys.exit(1)

if duplicates:
    print(f"ERRO: IDs de grupo duplicados: {', '.join(duplicates)}", file=sys.stderr)
    sys.exit(1)

print("groups.xml validado com sucesso.")
print("IDs encontrados:", ", ".join(ids))
PY

chown root:root "$GROUPS"
chmod 644 "$GROUPS"

ok "Grupo 1 (player) e grupo 6 (god) estão válidos no XML."

info "Lendo a configuração do banco em config.lua..."

TMP_ENV="$(mktemp)"
chmod 600 "$TMP_ENV"

export CONFIG_FILE="$CONFIG"
export TMP_ENV_FILE="$TMP_ENV"

python3 <<'PY'
import os
import re
import shlex
import sys
from pathlib import Path

config = Path(os.environ["CONFIG_FILE"])
output = Path(os.environ["TMP_ENV_FILE"])
text = config.read_text(encoding="utf-8", errors="replace")

def read_string(key, default=None):
    pattern = re.compile(
        rf'(?m)^[ \t]*{re.escape(key)}[ \t]*=[ \t]*["\']([^"\']*)["\']'
    )
    match = pattern.search(text)
    if match:
        return match.group(1)
    if default is not None:
        return default
    print(f"Não encontrei {key} no config.lua.", file=sys.stderr)
    sys.exit(1)

def read_number(key, default):
    pattern = re.compile(
        rf'(?m)^[ \t]*{re.escape(key)}[ \t]*=[ \t]*(\d+)'
    )
    match = pattern.search(text)
    return match.group(1) if match else str(default)

values = {
    "DB_HOST": read_string("sqlHost", "127.0.0.1"),
    "DB_PORT": read_number("sqlPort", 3306),
    "DB_USER": read_string("sqlUser"),
    "DB_PASS": read_string("sqlPass"),
    "DB_NAME": read_string("sqlDatabase"),
}

output.write_text(
    "\n".join(f"{key}={shlex.quote(value)}" for key, value in values.items()) + "\n",
    encoding="utf-8",
)
PY

# shellcheck disable=SC1090
source "$TMP_ENV"

[[ "$DB_NAME" == "baiak_tfs18" ]] || warn "O config.lua está apontando para o banco: $DB_NAME"

command -v mysql >/dev/null 2>&1 || {
    apt-get update
    DEBIAN_FRONTEND=noninteractive apt-get install -y default-mysql-client
}

MYSQL_CNF="$(mktemp)"
chmod 600 "$MYSQL_CNF"

cat > "$MYSQL_CNF" <<EOF
[client]
user=$DB_USER
password=$DB_PASS
host=$DB_HOST
port=$DB_PORT
protocol=tcp
default-character-set=utf8mb4
EOF

MYSQL=(mysql "--defaults-extra-file=$MYSQL_CNF" "$DB_NAME")

"${MYSQL[@]}" -Nse "SELECT 1;" >/dev/null ||
    fail "Não consegui acessar o banco definido no config.lua."

TABLE_EXISTS="$("${MYSQL[@]}" -Nse "
SELECT COUNT(*)
FROM information_schema.tables
WHERE table_schema = DATABASE()
  AND table_name = 'players';
")"

[[ "$TABLE_EXISTS" == "1" ]] || fail "A tabela players não existe em $DB_NAME."

DB_BACKUP="$BASE/backup_players_grupos_$STAMP.sql"

{
    echo "-- Backup antes da correção de grupos"
    echo "-- Data: $(date -Is)"
    echo "USE \`$DB_NAME\`;"
    "${MYSQL[@]}" --batch --skip-column-names -e "
        SELECT CONCAT(
            'UPDATE players SET group_id = ',
            group_id,
            ' WHERE id = ',
            id,
            '; -- ',
            REPLACE(name, '--', '')
        )
        FROM players
        WHERE name = 'Account Manager'
           OR group_id NOT IN (1,2,3,4,5,6)
           OR group_id >= 4;
    "
} > "$DB_BACKUP"

chmod 600 "$DB_BACKUP"
ok "Backup SQL dos grupos criado: $DB_BACKUP"

"${MYSQL[@]}" -e "
UPDATE players
SET group_id = 1
WHERE name = 'Account Manager';
"

if [[ -n "$GOD_NAME" ]]; then
    export GOD_NAME_VALUE="$GOD_NAME"
    GOD_NAME_HEX="$(python3 - <<'PY'
import os
print(os.environ["GOD_NAME_VALUE"].encode("utf-8").hex())
PY
)"
    "${MYSQL[@]}" -e "
    UPDATE players
    SET group_id = 6
    WHERE name = CONVERT(UNHEX('$GOD_NAME_HEX') USING utf8mb4);
    "
    ok "Personagem configurado como grupo 6: $GOD_NAME"
fi

ACCOUNT_MANAGER="$("${MYSQL[@]}" --table -e "
SELECT id, name, group_id, account_id
FROM players
WHERE name = 'Account Manager';
")"

printf '\n%s\n' "$ACCOUNT_MANAGER"

AM_COUNT="$("${MYSQL[@]}" -Nse "
SELECT COUNT(*)
FROM players
WHERE name = 'Account Manager'
  AND group_id = 1;
")"

[[ "$AM_COUNT" -ge 1 ]] ||
    fail "Não existe Account Manager com group_id 1 no banco."

printf '\nPersonagens administrativos encontrados:\n'
"${MYSQL[@]}" --table -e "
SELECT id, name, group_id, account_id
FROM players
WHERE group_id >= 4
ORDER BY group_id DESC, name;
" || true

printf '\n'
ok "Correção concluída."
info "Inicie SEM sair da pasta do projeto:"
printf '  cd %q\n' "$BASE"
printf '  ./tfs\n'
printf '\nNão execute o binário estando em outra pasta, pois os arquivos data/XML são relativos ao diretório atual.\n'
