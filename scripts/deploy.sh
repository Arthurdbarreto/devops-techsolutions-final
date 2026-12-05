#!/usr/bin/env bash
# Deploy TechSolutions em HML ou PROD por digest, com smoke test e rollback.
# Uso: bash scripts/deploy.sh hml|prod <IMAGEM@sha256:...> <VERSAO>
#   ex.: bash scripts/deploy.sh hml docker.io/arthurdbarreto/techsolutions@sha256:abc... 2.0.0
#   ex.: bash scripts/deploy.sh prod docker.io/arthurdbarreto/techsolutions@sha256:abc... 2.0.0
# - Salva o estado anterior em .deploy-state-<ambiente> ANTES de trocar.
# - So grava o novo estado DEPOIS que o smoke test passar.
# - Se o smoke falhar, restaura o digest/versao anterior e sai com erro.
set -euo pipefail

AMBIENTE="${1:?Uso: bash scripts/deploy.sh hml|prod IMAGEM@sha256:... VERSAO}"
IMAGEM="${2:?Informe a imagem por digest, ex.: docker.io/arthurdbarreto/techsolutions@sha256:...}"
VERSAO="${3:?Informe a versao, ex.: 2.0.0}"

case "$AMBIENTE" in
  hml)  PROJETO="techsolutions-hml";  PORTA_APP="8090" ;;
  prod) PROJETO="techsolutions-prod"; PORTA_APP="8092" ;;
  *) echo "Ambiente invalido: $AMBIENTE (use hml ou prod)"; exit 2 ;;
esac

ESTADO=".deploy-state-${AMBIENTE}"
echo "Deploy $AMBIENTE: projeto=$PROJETO imagem=$IMAGEM versao=$VERSAO porta=$PORTA_APP"

# Le o estado anterior, se existir (formato: IMAGEM=... / VERSAO=...)
IMAGEM_ANTERIOR=""
VERSAO_ANTERIOR=""
if [ -f "$ESTADO" ]; then
  # shellcheck disable=SC1090
  IMAGEM_ANTERIOR="$(sed -n 's/^IMAGEM=//p' "$ESTADO")"
  VERSAO_ANTERIOR="$(sed -n 's/^VERSAO=//p' "$ESTADO")"
  echo "Estado anterior: imagem=$IMAGEM_ANTERIOR versao=$VERSAO_ANTERIOR"
fi

fazer_deploy() {
  local img="$1" ver="$2"
  IMAGEM="$img" VERSAO="$ver" PORTA_APP="$PORTA_APP" \
    docker compose -p "$PROJETO" -f compose.deploy.yaml up -d --pull always
}

smoke_test() {
  local ver="$1"
  sleep 3
  local corpo
  corpo="$(curl -fsS "http://127.0.0.1:${PORTA_APP}/")" || return 1
  echo "$corpo" | grep -q "Versão ${ver}" || return 1
  return 0
}

rollback() {
  if [ -n "${IMAGEM_ANTERIOR:-}" ] && [ -n "${VERSAO_ANTERIOR:-}" ]; then
    echo "ROLLBACK: restaurando $AMBIENTE para $VERSAO_ANTERIOR ($IMAGEM_ANTERIOR)"
    fazer_deploy "$IMAGEM_ANTERIOR" "$VERSAO_ANTERIOR"
    if smoke_test "$VERSAO_ANTERIOR"; then
      echo "ROLLBACK OK: $AMBIENTE voltou para Versão $VERSAO_ANTERIOR"
    else
      echo "ROLLBACK FALHOU: confira manualmente $AMBIENTE"
    fi
  else
    echo "Sem estado anterior registrado: parando $AMBIENTE para nao deixar versao invalida no ar"
    docker compose -p "$PROJETO" -f compose.deploy.yaml down || true
  fi
}

fazer_deploy "$IMAGEM" "$VERSAO"

if smoke_test "$VERSAO"; then
  printf 'IMAGEM=%s\nVERSAO=%s\n' "$IMAGEM" "$VERSAO" > "$ESTADO"
  echo "DEPLOY OK: $AMBIENTE em Versão $VERSAO ($IMAGEM)"
  echo "Confira: curl -fsS http://127.0.0.1:${PORTA_APP}/"
  exit 0
else
  echo "FALHA no smoke test de $AMBIENTE (Versão $VERSAO): marcador nao encontrado ou HTTP falhou"
  echo "Codigo de saida: 1"
  rollback
  exit 1
fi
