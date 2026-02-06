# Makefile for Datadog Observability Pipelines - Buffering Demo
.PHONY: help up down logs build clean status disconnect reconnect buffer demo

# Default target
help:
	@echo "╔════════════════════════════════════════════════════════════════╗"
	@echo "║   Datadog Observability Pipelines - Buffering Demo             ║"
	@echo "║   Using official image: datadog/observability-pipelines-worker ║"
	@echo "╚════════════════════════════════════════════════════════════════╝"
	@echo ""
	@echo "Usage: make <target>"
	@echo ""
	@echo "📦 Lifecycle:"
	@echo "  up          Start all services (pulls official OPW image)"
	@echo "  down        Stop all services"
	@echo "  restart     Restart all services"
	@echo "  clean       Stop and remove all data (including buffer)"
	@echo "  logs        Follow all logs"
	@echo "  logs-opw    Follow OPW logs only"
	@echo ""
	@echo "🌐 Network Control:"
	@echo "  status      Show network and buffer status"
	@echo "  disconnect  Simulate network disconnect to Datadog"
	@echo "  reconnect   Restore network connection to Datadog"
	@echo "  buffer      Watch buffer status in real-time"
	@echo ""
	@echo "🎬 Demo Scenarios:"
	@echo "  demo        Run the full demo scenario (interactive)"
	@echo ""
	@echo "🔧 Tools:"
	@echo "  health      Check OPW health"
	@echo "  metrics     Show OPW metrics (buffer related)"

# =============================================================================
# Lifecycle targets
# =============================================================================

up:
	@echo "🚀 Starting Datadog Observability Pipelines Demo..."
	@echo ""
	@echo "📦 Using official image: datadog/observability-pipelines-worker:2.13.2"
	@echo ""
	@docker-compose up -d
	@echo ""
	@echo "✅ Demo started!"
	@echo ""
	@echo "📊 Endpoints:"
	@echo "   • OPW HTTP Source: http://localhost:8282"
	@echo "   • OPW API:         http://localhost:8686"
	@echo "   • Prometheus:      http://localhost:9598"
	@echo ""
	@echo "📝 Next steps:"
	@echo "   1. Run 'make logs' to see OPW output"
	@echo "   2. Run 'make status' to check the status"
	@echo "   3. Run 'make disconnect' to simulate network failure"
	@echo "   4. Run 'make reconnect' to restore and flush buffer"
	@echo ""
	@echo "💡 Tip: Run 'make demo' for a guided walkthrough"
	@echo ""

down:
	@echo "🛑 Stopping demo..."
	@docker-compose down

restart:
	@docker-compose restart

clean:
	@echo "🧹 Cleaning up (this will delete buffered data)..."
	@docker-compose down -v --remove-orphans
	@echo "✅ All containers and volumes removed"

logs:
	@docker-compose logs -f

logs-opw:
	@docker-compose logs -f opw

logs-generator:
	@docker-compose logs -f log-generator

# =============================================================================
# Network control targets
# =============================================================================

status:
	@./scripts/network-control.sh status

disconnect:
	@./scripts/network-control.sh disconnect

reconnect:
	@./scripts/network-control.sh reconnect

buffer:
	@./scripts/network-control.sh buffer-status

# =============================================================================
# Demo scenario
# =============================================================================

demo:
	@echo "╔════════════════════════════════════════════════════════════════╗"
	@echo "║   🎬 Datadog Observability Pipelines - Buffering Demo          ║"
	@echo "╚════════════════════════════════════════════════════════════════╝"
	@echo ""
	@echo "This demo will show how disk buffering protects against data loss"
	@echo "when network connectivity to Datadog is interrupted."
	@echo ""
	@echo "Steps:"
	@echo "  1. Show initial status (logs flowing to Datadog)"
	@echo "  2. Disconnect network (logs will buffer to disk)"
	@echo "  3. Wait 2 minutes while buffer fills"
	@echo "  4. Reconnect network (buffer flushes to Datadog)"
	@echo ""
	@read -p "Press Enter to start the demo..."
	@echo ""
	@echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
	@echo "Step 1: Initial Status"
	@echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
	@./scripts/network-control.sh status
	@echo ""
	@echo "💡 At this point, logs are being sent directly to Datadog."
	@echo "   Check Datadog Logs to see them arriving in real-time."
	@echo ""
	@read -p "Press Enter to disconnect network..."
	@echo ""
	@echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
	@echo "Step 2: Disconnecting Network"
	@echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
	@./scripts/network-control.sh disconnect
	@echo ""
	@echo "⏳ Waiting 2 minutes (120 seconds) for buffer to fill..."
	@echo ""
	@echo "💡 TIP: In another terminal, run 'make buffer' to watch the buffer grow!"
	@echo ""
	@sleep 120
	@echo ""
	@./scripts/network-control.sh status
	@echo ""
	@echo "📊 Notice the buffer size has increased!"
	@echo "   These logs are safely stored on disk."
	@echo ""
	@read -p "Press Enter to reconnect and flush buffer..."
	@echo ""
	@echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
	@echo "Step 3: Reconnecting Network"
	@echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
	@./scripts/network-control.sh reconnect
	@echo ""
	@echo "⏳ Waiting 10 seconds for buffer to flush..."
	@sleep 10
	@./scripts/network-control.sh status
	@echo ""
	@echo "╔════════════════════════════════════════════════════════════════╗"
	@echo "║   ✅ Demo Complete!                                            ║"
	@echo "╚════════════════════════════════════════════════════════════════╝"
	@echo ""
	@echo "📊 Check Datadog Logs now!"
	@echo ""
	@echo "   Filter by: source:opw-buffering-demo"
	@echo ""
	@echo "   You should see:"
	@echo "   • Logs that arrived BEFORE the disconnect"
	@echo "   • A gap during the disconnect period"
	@echo "   • A burst of BUFFERED logs after reconnection"
	@echo ""
	@echo "💡 Key takeaway: ZERO logs were lost thanks to disk buffering!"
	@echo ""

# =============================================================================
# Tools
# =============================================================================

health:
	@echo "🏥 OPW Health Check:"
	@curl -s http://localhost:8686/health 2>/dev/null | python3 -m json.tool 2>/dev/null || echo "❌ OPW not responding"

metrics:
	@echo "📊 OPW Metrics (buffer-related):"
	@echo ""
	@curl -s http://localhost:8686/api/v1/metrics 2>/dev/null | grep -E "(buffer_|component_sent)" | head -30 || echo "❌ Cannot fetch metrics"
	@echo ""

# Pull latest OPW image
pull:
	@echo "📥 Pulling latest OPW image..."
	@docker pull datadog/observability-pipelines-worker:2.13.2
