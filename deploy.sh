#!/bin/bash

# Usar Node.js 18 con nvm (no falla si no existe)
export NVM_DIR="$HOME/.nvm"
if [ -s "$NVM_DIR/nvm.sh" ]; then
  nvm use || echo "nvm use 18 no disponible, continuando con Node actual..."
else
  echo "nvm no encontrado ejecuta un entorno con NODE 18, continuando con Node actual..."
fi

# 🚀 Script de Deploy para Cloudflare Pages con Wrangler (versión pnpm)
# Autor: Alejandro Vega Piña
# Fecha: $(date +'%Y-%m-%d')

set -e  # Salir en caso de error

# Colores para output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
PURPLE='\033[0;35m'
CYAN='\033[0;36m'
NC='\033[0m' # No Color

# Función para imprimir con colores
print_step() { echo -e "${BLUE}� $1${NC}"; }
print_success() { echo -e "${GREEN}✅ $1${NC}"; }
print_warning() { echo -e "${YELLOW}⚠️  $1${NC}"; }
print_error() { echo -e "${RED}❌ $1${NC}"; }
print_info() { echo -e "${CYAN}ℹ️  $1${NC}"; }

section() {
    echo -e "\n${PURPLE}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
    echo -e "${PURPLE}📂 $1${NC}"
    echo -e "${PURPLE}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
}

# Banner
echo -e "${PURPLE}"
echo "╔══════════════════════════════════════════════════════════════╗"
echo "║                    🚀 CLOUDFLARE DEPLOY                     ║"
echo "║                  Alejandro Vega Piña Portfolio              ║"
echo "╚══════════════════════════════════════════════════════════════╝"
echo -e "${NC}"

# Verificar pnpm
section "Dependencias Base"
if ! command -v pnpm &> /dev/null; then
    print_warning "pnpm no está instalado. Instalando globalmente (requiere npm) 🛠️"
    if command -v npm &> /dev/null; then
        npm i -g pnpm || { print_error "Fallo instalando pnpm"; exit 1; }
    else
        print_error "No hay npm para instalar pnpm. Instala Node.js primero."; exit 1
    fi
    print_success "pnpm instalado correctamente 📦"
else
    print_info "pnpm detectado ✔"
    print_success "pnpm instalado."
fi

# Verificar wrangler (devDependency)
if ! pnpm exec wrangler --version &> /dev/null; then
    print_warning "Wrangler no encontrado. Añadiendo a devDependencies 📦"
    pnpm add -D wrangler || { print_error "No se pudo instalar wrangler"; exit 1; }
    print_success "Wrangler instalado 🧰"
else
    print_info "Wrangler detectado ✔"
    print_success "Wrangler instalado."
fi

# Función para verificar autenticación
check_auth() {
    print_step "Verificando autenticación con Cloudflare..."
    if pnpm exec wrangler whoami &> /dev/null; then
        USER=$(pnpm exec wrangler whoami 2>/dev/null | grep "You are logged in" | sed 's/.*as //' | sed 's/\..*//')
        print_success "Autenticado como: $USER"
        return 0
    else
        print_warning "No estás autenticado con Cloudflare"
        return 1
    fi
}

# Función para hacer login
do_login() {
    print_step "Iniciando proceso de autenticación..."
    pnpm exec wrangler login
    if [ $? -eq 0 ]; then
        print_success "Login exitoso"
    else
        print_error "Error en el login"
        exit 1
    fi
}

# Función para limpiar y preparar
prepare() {
    section "Preparación"
    print_step "📁 Preparando el proyecto (dependencias + entorno)"
    
    # Limpiar dependencias y dist si es necesario
    if [ "$1" = "--clean" ]; then
    print_step "🧹 Limpiando node_modules, out y pnpm-lock.yaml"
        rm -rf node_modules out pnpm-lock.yaml
        pnpm install
    fi
    
    print_success "Proyecto preparado"
}

# Función para build
build_project() {
    build_start=$(date +%s)
    build_start_human=$(date +'%Y-%m-%d %H:%M:%S')
    print_info "⏳ Inicio del build: $build_start_human"
    # Incrementar versión automáticamente en package.json
    section "Build"
    print_step "🔖 Incrementando versión (semver patch) en package.json"
    chmod u+w package.json  # Dar permiso de escritura para la modificación
    pnpm version patch --no-git-tag-version
    newVersion=$(grep '"version"' package.json | head -1 | sed -E 's/.*"version": *"([^\"]+)".*/\1/')
    print_info "🔖 Nueva versión lista: ${newVersion}"

    # Documentos modificados (emojis y check)
    echo -e "${GREEN}📝 Documentos modificados:${NC}"
    echo -e "   📦 package.json ${GREEN}✔${NC}"
    echo -e "   📄 src/lib/seo/constants.ts ${GREEN}✔${NC}"
    echo -e "   📘 README.md ${GREEN}✔${NC}"
    echo -e "   🛠️  deploy.sh ${GREEN}✔${NC}"

    # Actualizar versión y fecha en constants.ts SOLO dentro del objeto PORTFOLIO
    constants_file="src/lib/seo/constants.ts"
    newVersion=$(grep '"version"' package.json | head -1 | sed -E 's/.*"version": *"([^\"]+)".*/\1/')
    version_date=$(date +'%Y-%m-%d')
    print_step "📝 Actualizando versión y fecha en ${constants_file} (solo PORTFOLIO)"

    awk -v ver="$newVersion" -v fecha="$version_date" '
    BEGIN { inPortfolio=0 }
    /PORTFOLIO:/ { inPortfolio=1 }
    inPortfolio && /version:/ { sub(/version: .*/, "version: \x27" ver "\x27,"); }
    inPortfolio && /datePublished:/ { sub(/datePublished: .*/, "datePublished: \x27" fecha "\x27,"); }
    /},/ && inPortfolio { inPortfolio=0 }
    { print }
    ' "$constants_file" > "${constants_file}.tmp" && mv "${constants_file}.tmp" "$constants_file"

    print_success "📝 Versión y fecha actualizadas en constants.ts (PORTFOLIO)"

    # Actualizar versión en README.md
    readme_file="README.md"
    sed -i '' "s/\*\*versión\*\* .*/\*\*versión\*\* ${newVersion}/" "$readme_file"
    print_success "📝 Versión actualizada en README.md"

    print_step "🏗️ Ejecutando build (next build)"
    pnpm build

    # Si no existe carpeta out intentar export estático
    if [ ! -d "out" ]; then
    print_step "📤 Generando export estático (next export)"
        pnpm export || { print_error "next export falló"; exit 1; }
    fi

    if [ -d "out" ]; then
    print_success "🟢 Build + export completados"
        # Mostrar tamaño total del build en MB
        local size_kb=$(du -sk out | cut -f1)
        local size_mb=$(awk "BEGIN {printf \"%.2f\", ${size_kb}/1024}")
    print_info "📊 Tamaño total del build: ${size_mb} MB"
        # Mostrar los 5 archivos o carpetas más pesados dentro de out
    print_info "🗂️  Top 5 archivos/directorios más pesados:" 
        du -ah out | sort -rh | head -n 5
    else
        print_error "Error: directorio out no encontrado"
        exit 1
    fi
    build_end=$(date +%s)
    build_end_human=$(date +'%Y-%m-%d %H:%M:%S')
    build_duration=$((build_end - build_start))
    print_info "⏳ Fin del build: $build_end_human"
    print_info "⏳ Duración del build: ${build_duration}s"
}

# Función para deploy
deploy_site() {
    deploy_start=$(date +%s)
    deploy_start_human=$(date +'%Y-%m-%d %H:%M:%S')
    print_info "⏳ Inicio del deploy a Cloudflare: $deploy_start_human"
    local preview_mode="$1"
    
    if [ "$preview_mode" = "--preview" ]; then
        section "Deploy Preview"
        print_step "🚀 Desplegando en modo preview (branch=preview)"
    pnpm exec wrangler pages deploy out --project-name=aprendisaje-paralelo --branch=preview --commit-dirty=true
    print_success "✅ Deploy preview completado"
        print_info "Revisa el dashboard para ver la URL de preview"
    else
    section "Deploy Producción"
    print_step "🚀 Desplegando a producción (Cloudflare Pages)"
    pnpm exec wrangler pages deploy out --project-name=aprendisaje-paralelo --commit-dirty=true
    print_success "✅ Deploy producción completado"
        print_info "URL de producción: https://proyectos.millahue.tech/"
    fi
    deploy_end=$(date +%s)
    deploy_end_human=$(date +'%Y-%m-%d %H:%M:%S')
    deploy_duration=$((deploy_end - deploy_start))
    print_info "⏳ Fin del deploy: $deploy_end_human"
    print_info "⏳ Duración del deploy: ${deploy_duration}s"
}

# Función para mostrar ayuda
show_help() {
    echo -e "${YELLOW}Uso: $0 [opciones]${NC}"
    echo ""
    echo "Opciones:"
    echo "  --help         Mostrar esta ayuda"
    echo "  --login        Solo hacer login a Cloudflare"
    echo "  --build        Solo hacer build del proyecto"
    echo "  --preview      Deploy en modo preview"
    echo "  --clean        Limpiar node_modules antes del deploy"
    echo "  --force        Limpiar, build y deploy forzado"
    echo ""
    echo "Ejemplos:"
    echo "  $0              # Deploy normal"
    echo "  $0 --preview    # Deploy de preview"
    echo "  $0 --force      # Deploy forzado con limpieza"
    echo "  $0 --login      # Solo login"
}

# Main logic
case "$1" in
    --help)
        show_help
        exit 0
        ;;
    --login)
        do_login
        exit 0
        ;;
    --build)
        prepare
        build_project
        exit 0
        ;;
    --preview)
        if ! check_auth; then
            do_login
        fi
        prepare
        build_project
        deploy_site --preview
        ;;
    --clean)
        if ! check_auth; then
            do_login
        fi
        prepare --clean
        build_project
        deploy_site
        ;;
    --force)
        if ! check_auth; then
            do_login
        fi
        prepare --clean
        build_project
        deploy_site
        ;;
    "")
        # Deploy normal
        if ! check_auth; then
            do_login
        fi
        prepare
        build_project
        deploy_site
        ;;
    *)
        print_error "Opción desconocida: $1"
        show_help
        exit 1
        ;;
esac

# Guardar tiempo de inicio global
start_time=$(date +%s)
start_human=$(date +'%Y-%m-%d %H:%M:%S')
print_info "⏱️ Inicio del deploy: $start_human"

# Final
end_time=$(date +%s)
end_human=$(date +'%Y-%m-%d %H:%M:%S')
total_duration=$((end_time - start_time))

echo -e "${GREEN}"
echo "╔══════════════════════════════════════════════════════════════╗"
echo "║                    🎉 DEPLOY COMPLETADO 🚀                  ║"
echo "╚══════════════════════════════════════════════════════════════╝"
echo -e "${NC}"

print_info "🌐 Sitio web: https://metaverso.millahue.tech/"
print_info "⏱️ Inicio del deploy: $start_human"
print_info "⏱️ Fin del deploy: $end_human"
print_info "⏱️ Duración total del proceso: ${total_duration}s"

# Mostrar peso total del build y archivos más pesados
if [ -d "out" ]; then
  size_kb=$(du -sk out | cut -f1)
  size_mb=$(echo "scale=2; $size_kb/1024" | bc)
  print_info "📦 Peso total del build: ${size_mb} MB"
  print_info "🏋️‍♂️ Top 15 archivos/directorios más pesados:"
  du -ah out | sort -rh | head -n 15 | sed 's/^/    • /'
fi

# Datos adicionales
print_info "📋 Datos adicionales:"
print_info "  • 📅 Fecha de deploy: $(date +'%Y-%m-%d %H:%M:%S')"
print_info "  • 🔖 Commit actual: $(git rev-parse --short HEAD)"
print_info "  • 🌿 Branch activo: $(git rev-parse --abbrev-ref HEAD)"

