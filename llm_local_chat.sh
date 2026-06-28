#!/bin/bash
set -e

# =========================================================
# CONFIG
# =========================================================
CONTAINER="ollama"
IMAGE="ollama/ollama"
DEFAULT_MODEL="gemma3:1b"
PORT="11434"

# =========================================================
# MODELOS
# =========================================================
MODELS_DATA=(
  "smollm2:135m|⚡ ULTRA leve (~100MB)"
  "smollm2:1.7b|🚀 Muito leve (~1.1GB)"
  "gemma3:1b|🪶 Leve padrão (~800MB)"

  "qwen3:1.7b|💬 Chat leve rápido"
  "llama3.2:3b|💬 Leve estável"
  "qwen3:4b|💬 Leve forte"
  "gemma3:4b|💬 Leve qualidade boa"

  "qwen2.5-coder:1.5b|⌨️ Coder leve (autocomplete)"

  "llama3.1:8b|🧠 Uso geral estável"
  "qwen3:8b|🧠 Uso geral bom"

  "qwen2.5-coder:14b|🔥 Coder bom (prod)"
  "deepseek-coder:6.7b|💻 Coder leve rápido"
  "deepseek-coder:33b|💻 Coder pesado forte"

  "qwen2.5-coder:32b|🧩 TOP coding (equilíbrio)"
  "deepseek-r1:14b|🧠 Raciocínio forte"
  "deepseek-r1:32b|🧠 Raciocínio pesado"
  "llama3.3:70b|💬 LLM gigante geral"
)

# =========================================================
# FUNÇÕES
# =========================================================

get_installed() {
    docker exec "$CONTAINER" ollama list 2>/dev/null | awk 'NR>1 {print $1}' || true
}

ensure_image() {
    docker image inspect "$IMAGE" >/dev/null 2>&1 || docker pull "$IMAGE"
}

ensure_container() {
    if ! docker ps -a --format '{{.Names}}' | grep -qx "$CONTAINER"; then
        docker run -d \
            --name "$CONTAINER" \
            --restart unless-stopped \
            -p ${PORT}:11434 \
            "$IMAGE"
    fi

    docker start "$CONTAINER" >/dev/null 2>&1 || true
}

print_models() {
    local installed
    installed=$(get_installed)

    echo
    echo "============================================================================================"
    echo " MODELOS DISPONÍVEIS"
    echo "============================================================================================"

    for i in "${!MODELS_DATA[@]}"; do
        IFS="|" read -r model desc <<< "${MODELS_DATA[$i]}"

        if echo "$installed" | grep -qx "$model"; then
            mark="*"
        else
            mark=" "
        fi

        printf "[%02d] %s %-25s %s\n" "$((i+1))" "$mark" "$model" "$desc"
    done

    echo "============================================================================================"
    echo "ENTER = padrão ($DEFAULT_MODEL)"
    echo "- = remover modelos"
    echo "============================================================================================"
}

select_model() {
    local choice

    while true; do
        read -p "Escolha: " choice

        # remover
        if [ "$choice" = "-" ]; then
            echo "-"
            return
        fi

        # padrão
        if [ -z "$choice" ]; then
            echo "$DEFAULT_MODEL"
            return
        fi

        # número válido
        if [[ "$choice" =~ ^[0-9]+$ ]] &&
           [ "$choice" -ge 1 ] &&
           [ "$choice" -le "${#MODELS_DATA[@]}" ]; then

            IFS="|" read -r model _ <<< "${MODELS_DATA[$((choice-1))]}"
            echo "$model"
            return
        fi

        echo "❌ Modelo inválido. Tente novamente."
    done
}

remove_models() {
    echo
    echo "Digite números separados por vírgula (ex: 1,5,12)"
    echo "* = apagar container inteiro"
    echo

    read -p "Remover: " del

    if [ "$del" = "*" ]; then
        read -p "Tem certeza? [S/n]: " confirm

        # padrão PT-BR: S = sim
        if [[ -z "$confirm" || "$confirm" =~ ^[Ss]$ ]]; then
            docker stop "$CONTAINER" >/dev/null 2>&1 || true
            docker rm -f "$CONTAINER"
            echo "🗑️ Container removido."
            exit 0
        else
            echo "Cancelado."
            return
        fi
    fi

    IFS=',' read -ra items <<< "$del"

    for idx in "${items[@]}"; do
        idx=$(echo "$idx" | xargs)

        if [[ "$idx" =~ ^[0-9]+$ ]] &&
           [ "$idx" -ge 1 ] &&
           [ "$idx" -le "${#MODELS_DATA[@]}" ]; then

            IFS="|" read -r model _ <<< "${MODELS_DATA[$((idx-1))]}"
            echo "🗑️ Removendo $model..."
            docker exec "$CONTAINER" ollama rm "$model" || true
        else
            echo "⚠️ Índice inválido: $idx"
        fi
    done
}

download_model() {
    local model="$1"

    installed=$(get_installed)

    if ! echo "$installed" | grep -qx "$model"; then
        echo
        echo "⬇️ Baixando $model..."
        docker exec "$CONTAINER" ollama pull "$model"
    fi
}

# =========================================================
# INIT
# =========================================================
ensure_image
ensure_container

echo
echo "============================================================================================"
echo "🤖 OLLAMA LOCAL DASHBOARD"
echo "📡 Porta: $PORT"
echo "📦 Container: $CONTAINER"
echo "============================================================================================"

# =========================================================
# LOOP PRINCIPAL
# =========================================================
while true; do

    print_models
    model=$(select_model)

    if [ "$model" = "-" ]; then
        remove_models
        continue
    fi

    download_model "$model"

    echo
    echo "============================================================================================"
    echo "📦 Modelo ativo: $model"
    echo "============================================================================================"

    read -p "Entrar no chat? [S/n]: " go_chat

    if [[ -z "$go_chat" || "$go_chat" =~ ^[Ss]$ ]]; then
        exec docker exec -it "$CONTAINER" ollama run "$model"
    else
        echo "🚀 API: http://localhost:$PORT"
        exit 0
    fi

done
