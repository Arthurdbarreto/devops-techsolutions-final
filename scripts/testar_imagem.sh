#!/usr/bin/env bash
# Smoke test de imagem TechSolutions.
# Uso: bash scripts/testar_imagem.sh <imagem:tag> [versao-esperada]
#   ex.: bash scripts/testar_imagem.sh docker.io/arthurdbarreto/techsolutions:2.0.0 2.0.0
# Se a versao nao for informada, le o arquivo VERSION.
# Sai com codigo nao-zero se a pagina nao responder ou nao contiver o marcador.
set -euo pipefail

IMAGEM="${1:?Uso: bash scripts/testar_imagem.sh <imagem:tag> [versao]}"
VERSAO_ESPERADA="${2:-$(cat VERSION | tr -d '[:space:]')}"
NOME="techsolutions-smoke-$$"
PORTA="18080"

echo "Smoke test: imagem=$IMAGEM versao-esperada=$VERSAO_ESPERADA"

cleanup() {
  docker rm -f "$NOME" >/dev/null 2>&1 || true
}
trap cleanup EXIT

docker run -d --rm --name "$NOME" -p "127.0.0.1:${PORTA}:80" "$IMAGEM" >/dev/null

# Aguarda ate 30s pela resposta HTTP 200
for i in $(seq 1 30); do
  if curl -fsS "http://127.0.0.1:${PORTA}/" -o /tmp/techsolutions-smoke.html 2>/dev/null; then
    break
  fi
  sleep 1
  if [ "$i" -eq 30 ]; then
    echo "FALHA: imagem nao respondeu HTTP 200 em 30s"
    exit 1
  fi
done

if grep -q "Versão ${VERSAO_ESPERADA}" /tmp/techsolutions-smoke.html; then
  echo "OK: marcador 'Versão ${VERSAO_ESPERADA}' encontrado em ${IMAGEM}"
else
  echo "FALHA: marcador 'Versão ${VERSAO_ESPERADA}' NAO encontrado em ${IMAGEM}"
  echo "--- conteudo recebido ---"
  cat /tmp/techsolutions-smoke.html || true
  exit 1
fi
