#!/bin/bash

#===============================================================================
# Nginx Log Analyser
# Description: Analyse les logs d'accès Nginx et extrait les statistiques clés
# Usage: ./nginx-log-analyzer.sh <log-file>
#===============================================================================

# Couleurs
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
BOLD='\033[1m'
NC='\033[0m'

# Variables
LOG_FILE=""
TOTAL_LINES=0

#-------------------------------------------------------------------------------
# Fonctions utilitaires
#-------------------------------------------------------------------------------

print_header() {
    echo -e "\n${BOLD}${BLUE}════════════════════════════════════════════════════════════════${NC}"
    echo -e "${BOLD}${BLUE}  $1${NC}"
    echo -e "${BOLD}${BLUE}════════════════════════════════════════════════════════════════${NC}\n"
}

print_stat() {
    local rank=$1
    local value=$2
    local count=$3
    local percent=$4
    
    # Barre de progression visuelle
    local bar_length=30
    local filled=$(awk "BEGIN {printf \"%d\", ($percent/100) * $bar_length}")
    local bar=$(printf "%0.s█" $(seq 1 $filled))
    local empty=$(printf "%0.s░" $(seq 1 $((bar_length - filled))))
    
    printf "${CYAN}%d.${NC} %-40s ${YELLOW}%6s${NC} requests [${GREEN}%s${NC}%s] ${CYAN}%5.1f%%${NC}\n" \
        "$rank" "$value" "$count" "$bar" "$empty" "$percent"
}

show_help() {
    echo -e "${BOLD}Usage:${NC} $0 <log-file> [OPTIONS]"
    echo ""
    echo "Options:"
    echo "  -i, --ip          Afficher uniquement les top IP"
    echo "  -p, --path        Afficher uniquement les top chemins"
    echo "  -s, --status      Afficher uniquement les top codes HTTP"
    echo "  -u, --user-agent  Afficher uniquement les top User-Agents"
    echo "  -e, --errors      Afficher uniquement les erreurs (4xx, 5xx)"
    echo "  -h, --help        Afficher cette aide"
    echo ""
    echo "Exemples:"
    echo "  $0 /var/log/nginx/access.log"
    echo "  $0 access.log --ip"
    echo "  $0 access.log -e"
}

check_dependencies() {
    local deps=("awk" "sort" "uniq" "grep" "sed")
    for dep in "${deps[@]}"; do
        if ! command -v "$dep" &> /dev/null; then
            echo -e "${RED}Erreur: $dep n'est pas installé${NC}"
            exit 1
        fi
    done
}

#-------------------------------------------------------------------------------
# Fonctions d'analyse
#-------------------------------------------------------------------------------

analyze_ip() {
    print_header "TOP 5 IP ADDRESSES WITH THE MOST REQUESTS"
    
    # Format Nginx standard: $remote_addr - $remote_user [$time_local] ...
    local ips=$(awk '{print $1}' "$LOG_FILE" | sort | uniq -c | sort -rn | head -5)
    
    local total_ip_requests=$(echo "$ips" | awk '{sum+=$1} END {print sum}')
    
    echo "$ips" | while read count ip; do
        local percent=$(awk "BEGIN {printf \"%.2f\", ($count / $TOTAL_LINES) * 100}")
        local rank=$((++i))
        print_stat "$rank" "$ip" "$count" "$percent"
    done
}

analyze_paths() {
    print_header "TOP 5 MOST REQUESTED PATHS"
    
    # Extraction du chemin (7ème champ: "GET /path HTTP/1.1")
    local paths=$(awk '{print $7}' "$LOG_FILE" | sort | uniq -c | sort -rn | head -5)
    
    local i=0
    echo "$paths" | while read count path; do
        local percent=$(awk "BEGIN {printf \"%.2f\", ($count / $TOTAL_LINES) * 100}")
        local rank=$((++i))
        # Tronquer le chemin s'il est trop long
        local display_path="$path"
        if [ ${#path} -gt 40 ]; then
            display_path="${path:0:37}..."
        fi
        print_stat "$rank" "$display_path" "$count" "$percent"
    done
}

analyze_status() {
    print_header "TOP 5 RESPONSE STATUS CODES"
    
    # Extraction du code status (9ème champ)
    local codes=$(awk '{print $9}' "$LOG_FILE" | grep -E '^[0-9]{3}$' | sort | uniq -c | sort -rn | head -5)
    
    local i=0
    echo "$codes" | while read count code; do
        local percent=$(awk "BEGIN {printf \"%.2f\", ($count / $TOTAL_LINES) * 100}")
        local rank=$((++i))
        
        # Couleur selon le code
        local color=$GREEN
        if [[ $code == 4* ]]; then color=$YELLOW; fi
        if [[ $code == 5* ]]; then color=$RED; fi
        
        printf "${CYAN}%d.${NC} ${color}%s${NC} - %s requests (${CYAN}%.1f%%${NC})\n" \
            "$rank" "$code" "$count" "$percent"
    done
}

analyze_user_agents() {
    print_header "TOP 5 USER AGENTS"
    
    # Extraction du User-Agent (entre guillemets après le référent)
    local agents=$(awk -F'"' '{print $6}' "$LOG_FILE" | sort | uniq -c | sort -rn | head -5)
    
    local i=0
    echo "$agents" | while read count agent; do
        local percent=$(awk "BEGIN {printf \"%.2f\", ($count / $TOTAL_LINES) * 100}")
        local rank=$((++i))
        # Simplifier l'agent (prendre juste le navigateur/OS principal)
        local simple_agent=$(echo "$agent" | sed 's/.*(\([^)]*\)).*/\1/' | cut -c1-40)
        if [ -z "$simple_agent" ] || [ "$simple_agent" == "$agent" ]; then
            simple_agent=$(echo "$agent" | cut -d' ' -f1 | cut -c1-40)
        fi
        printf "${CYAN}%d.${NC} %-40s ${YELLOW}%6s${NC} requests (${CYAN}%.1f%%${NC})\n" \
            "$rank" "$simple_agent" "$count" "$percent"
        echo -e "    ${BLUE}Full:${NC} ${agent:0:80}..."
    done
}

analyze_errors() {
    print_header "ANALYSE DES ERREURS (4xx et 5xx)"
    
    local errors=$(awk '$9 ~ /^[45][0-9]{2}$/ {print $9, $7, $1}' "$LOG_FILE" | sort | uniq -c | sort -rn | head -10)
    
    if [ -z "$errors" ]; then
        echo -e "${GREEN}Aucune erreur 4xx ou 5xx trouvée !${NC}"
        return
    fi
    
    echo -e "${BOLD}%-8s %-10s %-40s %s${NC}" "Count" "Status" "Path" "IP"
    echo "--------------------------------------------------------------------------------"
    
    echo "$errors" | while read count status path ip; do
        local color=$YELLOW
        if [[ $status == 5* ]]; then color=$RED; fi
        printf "%-8s ${color}%-10s${NC} %-40s %s\n" "$count" "$status" "$path" "$ip"
    done
}

show_summary() {
    print_header "RÉSUMÉ GLOBAL"
    
    local unique_ips=$(awk '{print $1}' "$LOG_FILE" | sort -u | wc -l)
    local unique_paths=$(awk '{print $7}' "$LOG_FILE" | sort -u | wc -l)
    local total_bytes=$(awk '{sum+=$10} END {printf "%.2f", sum/1024/1024}' "$LOG_FILE")
    local error_4xx=$(awk '$9 ~ /^4[0-9]{2}$/' "$LOG_FILE" | wc -l)
    local error_5xx=$(awk '$9 ~ /^5[0-9]{2}$/' "$LOG_FILE" | wc -l)
    
    echo -e "${CYAN}Fichier analysé:${NC}     $LOG_FILE"
    echo -e "${CYAN}Lignes totales:${NC}      $TOTAL_LINES"
    echo -e "${CYAN}IP uniques:${NC}         $unique_ips"
    echo -e "${CYAN}Chemins uniques:${NC}    $unique_paths"
    echo -e "${CYAN}Volume total:${NC}       ${total_bytes} MB"
    echo -e "${CYAN}Erreurs 4xx:${NC}         ${YELLOW}$error_4xx${NC}"
    echo -e "${CYAN}Erreurs 5xx:${NC}         ${RED}$error_5xx${NC}"
}

#-------------------------------------------------------------------------------
# Fonction principale
#-------------------------------------------------------------------------------

main() {
    # Vérification des arguments
    if [ $# -eq 0 ]; then
        show_help
        exit 1
    fi
    
    LOG_FILE="$1"
    
    # Vérifier si le fichier existe
    if [ ! -f "$LOG_FILE" ]; then
        echo -e "${RED}Erreur: Le fichier '$LOG_FILE' n'existe pas${NC}"
        exit 1
    fi
    
    # Compter les lignes totales
    TOTAL_LINES=$(wc -l < "$LOG_FILE")
    
    if [ $TOTAL_LINES -eq 0 ]; then
        echo -e "${RED}Erreur: Le fichier est vide${NC}"
        exit 1
    fi
    
    # Vérifier le format du log
    if ! head -1 "$LOG_FILE" | grep -qE '^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+'; then
        echo -e "${YELLOW}Attention: Le format du fichier ne semble pas être du Nginx standard${NC}"
    fi
    
    # Affichage bannière
    echo -e "${BOLD}${GREEN}"
    cat << "EOF"
    _   __      _               _____                       
   / | / /   __(_)___ _____    / ___/__  ______  ____  ____ 
  /  |/ / | / / / __ `/ __ \   \__ \/ / / / __ \/ __ \/ __ \
 / /|  /| |/ / / /_/ / / / /  ___/ / /_/ / /_/ / /_/ / /_/ /
/_/ |_/ |___/_/\__, /_/ /_/  /____/\__,_/ .___/\____/ .___/ 
              /____/                   /_/         /_/      
EOF
    echo -e "${NC}"
    echo -e "${CYAN}Fichier:${NC} $LOG_FILE (${TOTAL_LINES} lignes)"
    
    # Analyse selon les options
    case "$2" in
        -i|--ip)
            analyze_ip
            ;;
        -p|--path)
            analyze_paths
            ;;
        -s|--status)
            analyze_status
            ;;
        -u|--user-agent)
            analyze_user_agents
            ;;
        -e|--errors)
            analyze_errors
            ;;
        -h|--help)
            show_help
            ;;
        *)
            # Analyse complète par défaut
            analyze_ip
            analyze_paths
            analyze_status
            analyze_user_agents
            show_summary
            ;;
    esac
}

# Lancement
check_dependencies
main "$@"