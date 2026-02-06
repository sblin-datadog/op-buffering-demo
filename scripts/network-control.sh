#!/bin/bash
# Network Control Script for OPW Buffering Demo
# Uses Docker network disconnect/connect to simulate network issues

set -e

CONTAINER_NAME="opw-worker"
INTERNET_NETWORK="opw-demo-internet"

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
CYAN='\033[0;36m'
NC='\033[0m' # No Color

function show_help() {
    echo -e "${CYAN}╔════════════════════════════════════════════════════════════╗${NC}"
    echo -e "${CYAN}║   Network Control Script for OPW Buffering Demo            ║${NC}"
    echo -e "${CYAN}╚════════════════════════════════════════════════════════════╝${NC}"
    echo ""
    echo "Usage: $0 <command>"
    echo ""
    echo "Commands:"
    echo "  status              Show current network status"
    echo "  disconnect          Simulate complete network disconnect to Datadog"
    echo "  reconnect           Restore network connection to Datadog"
    echo "  buffer-status       Show current buffer status"
    echo "  help                Show this help message"
    echo ""
    echo "Examples:"
    echo "  $0 status           # Check if OPW can reach Datadog"
    echo "  $0 disconnect       # Cut network - logs will buffer"
    echo "  $0 reconnect        # Restore - buffered logs will flush"
    echo ""
}

function check_container() {
    if ! docker ps --format '{{.Names}}' | grep -q "^${CONTAINER_NAME}$"; then
        echo -e "${RED}Error: Container '${CONTAINER_NAME}' is not running${NC}"
        echo "Start the demo first: docker-compose up -d"
        exit 1
    fi
}

function is_connected() {
    # Check if container is connected to the internet network
    docker network inspect ${INTERNET_NETWORK} --format '{{range .Containers}}{{.Name}} {{end}}' 2>/dev/null | grep -q "${CONTAINER_NAME}"
}

function show_status() {
    check_container
    
    echo -e "${CYAN}╔════════════════════════════════════════════════════════════╗${NC}"
    echo -e "${CYAN}║   OPW Buffering Demo - Network Status                      ║${NC}"
    echo -e "${CYAN}╚════════════════════════════════════════════════════════════╝${NC}"
    echo ""
    
    # Check network connectivity
    if is_connected; then
        echo -e "  🌐 Network to Datadog: ${GREEN}CONNECTED${NC}"
        echo -e "     Logs are being sent directly to Datadog"
    else
        echo -e "  🔌 Network to Datadog: ${RED}DISCONNECTED${NC}"
        echo -e "     ${YELLOW}Logs are being buffered to disk!${NC}"
    fi
    echo ""
    
    # Check OPW health
    
    #echo -e "  📊 OPW Health:"
    #HEALTH=$(curl -s http://localhost:8686/health 2>/dev/null || echo "unreachable")
    #if [ "$HEALTH" != "unreachable" ]; then
    #    echo -e "     Status: ${GREEN}Healthy${NC}"
    #else
    #    echo -e "     Status: ${RED}Unreachable${NC}"
    #fi
    #echo ""
    
    # Show buffer metrics if available
    echo -e "  💾 Buffer Status:"
    METRICS=$(curl -s http://localhost:8686/api/v1/metrics 2>/dev/null || echo "")
    if [ -n "$METRICS" ]; then
        # Extract buffer-related metrics
        BUFFER_SIZE=$(echo "$METRICS" | grep -oP 'buffer_byte_size{[^}]*} \K[0-9.]+' | head -1 || echo "0")
        BUFFER_EVENTS=$(echo "$METRICS" | grep -oP 'buffer_events{[^}]*} \K[0-9.]+' | head -1 || echo "0")
        
        if [ -n "$BUFFER_SIZE" ] && [ "$BUFFER_SIZE" != "0" ]; then
            # Convert bytes to human readable
            BUFFER_MB=$(echo "scale=2; $BUFFER_SIZE / 1048576" | bc 2>/dev/null || echo "$BUFFER_SIZE bytes")
            echo -e "     Buffer size: ${YELLOW}${BUFFER_MB} MB${NC}"
        else
            echo -e "     Buffer size: ${GREEN}Empty (0 bytes)${NC}"
        fi
        
        if [ -n "$BUFFER_EVENTS" ] && [ "$BUFFER_EVENTS" != "0" ]; then
            echo -e "     Buffered events: ${YELLOW}${BUFFER_EVENTS}${NC}"
        else
            echo -e "     Buffered events: ${GREEN}0${NC}"
        fi
    else
        echo -e "     ${YELLOW}Unable to fetch metrics${NC}"
    fi
    echo ""
}

function disconnect() {
    check_container
    
    if ! is_connected; then
        echo -e "${YELLOW}Network already disconnected${NC}"
        return 0
    fi
    
    echo -e "${YELLOW}🔌 Disconnecting OPW from internet...${NC}"
    docker network disconnect ${INTERNET_NETWORK} ${CONTAINER_NAME}
    
    echo ""
    echo -e "${RED}╔════════════════════════════════════════════════════════════╗${NC}"
    echo -e "${RED}║   🔌 NETWORK DISCONNECTED                                  ║${NC}"
    echo -e "${RED}╚════════════════════════════════════════════════════════════╝${NC}"
    echo ""
    echo -e "  The OPW Worker can no longer reach Datadog."
    echo -e "  ${YELLOW}Incoming logs will now be buffered to disk.${NC}"
    echo ""
    echo -e "  Run '${CYAN}$0 buffer-status${NC}' to watch the buffer grow."
    echo -e "  Run '${CYAN}$0 reconnect${NC}' to restore connectivity."
    echo ""
}

function reconnect() {
    check_container
    
    if is_connected; then
        echo -e "${YELLOW}Network already connected${NC}"
        return 0
    fi
    
    echo -e "${GREEN}🔄 Reconnecting OPW to internet...${NC}"
    docker network connect ${INTERNET_NETWORK} ${CONTAINER_NAME}
    
    echo ""
    echo -e "${GREEN}╔════════════════════════════════════════════════════════════╗${NC}"
    echo -e "${GREEN}║   ✅ NETWORK RECONNECTED                                   ║${NC}"
    echo -e "${GREEN}╚════════════════════════════════════════════════════════════╝${NC}"
    echo ""
    echo -e "  The OPW Worker can now reach Datadog again."
    echo -e "  ${CYAN}Buffered logs will be flushed to Datadog.${NC}"
    echo ""
    echo -e "  Check Datadog Logs to see the buffered data arriving!"
    echo -e "  Filter by: ${CYAN}source:opw-demo${NC}"
    echo ""
}

function buffer_status() {
    check_container
    
    echo -e "${CYAN}Watching buffer status... (Press Ctrl+C to stop)${NC}"
    echo ""
    
    while true; do
        METRICS=$(curl -s http://localhost:8686/api/v1/metrics 2>/dev/null || echo "")
        
        if [ -n "$METRICS" ]; then
            # Clear line and print status
            echo -ne "\r\033[K"
            
            # Network status
            if is_connected; then
                echo -ne "🌐 ${GREEN}CONNECTED${NC} | "
            else
                echo -ne "🔌 ${RED}DISCONNECTED${NC} | "
            fi
            
            # Buffer metrics
            BUFFER_SIZE=$(echo "$METRICS" | grep -oP 'buffer_byte_size{[^}]*} \K[0-9.]+' | head -1 || echo "0")
            BUFFER_EVENTS=$(echo "$METRICS" | grep -oP 'buffer_events{[^}]*} \K[0-9.]+' | head -1 || echo "0")
            SENT=$(echo "$METRICS" | grep -oP 'component_sent_events_total{[^}]*component_id="datadog_logs"[^}]*} \K[0-9.]+' | head -1 || echo "0")
            
            if [ -n "$BUFFER_SIZE" ] && [ "$BUFFER_SIZE" != "0" ]; then
                BUFFER_MB=$(printf "%.2f" $(echo "scale=2; $BUFFER_SIZE / 1048576" | bc 2>/dev/null) 2>/dev/null || echo "$BUFFER_SIZE")
                echo -ne "💾 Buffer: ${YELLOW}${BUFFER_MB} MB${NC} | "
            else
                echo -ne "💾 Buffer: ${GREEN}0 MB${NC} | "
            fi
            
            echo -ne "📤 Sent: ${SENT:-0} events"
        else
            echo -ne "\r\033[K${RED}Unable to fetch metrics${NC}"
        fi
        
        sleep 1
    done
}

# Main
case "${1:-help}" in
    status)
        show_status
        ;;
    disconnect)
        disconnect
        ;;
    reconnect)
        reconnect
        ;;
    buffer-status|buffer)
        buffer_status
        ;;
    help|--help|-h)
        show_help
        ;;
    *)
        echo -e "${RED}Unknown command: $1${NC}"
        echo ""
        show_help
        exit 1
        ;;
esac
