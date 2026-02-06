# Datadog Observability Pipelines - Buffering Demo

This demo showcases the **disk buffering** capabilities of [Datadog Observability Pipelines](https://docs.datadoghq.com/observability_pipelines/). It demonstrates how the Observability Pipelines Worker (OPW) continues to collect logs even during network issues, then transmits them to Datadog once the connection is restored.

## 🎯 Demo Objectives

1. **Demonstrate disk buffering**: Logs are stored on disk when Datadog is unreachable
2. **Simulate network issues**: Complete disconnection to Datadog
3. **Prove resilience**: Zero data loss thanks to persistent buffering
4. **Use the real Datadog OPW**: Official `datadog/observability-pipelines-worker` image

## 🏗️ Architecture

```
┌─────────────────┐     ┌─────────────────────────────────────┐     ┌─────────────┐
│  Log Generator  │────▶│  Datadog OPW (Official Image)       │────▶│   Datadog   │
│  (Python)       │     │  datadog/observability-pipelines-   │     │   Logs      │
│                 │     │  worker:2.13.2                      │     │             │
│  JSON logs      │     │                                     │     │  Intake     │
│  50 logs/s      │     │  ┌───────────────────────────────┐  │     │             │
│                 │     │  │   📀 Disk Buffer              │  │     │             │
└─────────────────┘     │  │   5GB persistent storage      │ │      │             │
                        │  │   Survives restarts           │ │      │             │
                        │  └───────────────────────────────┘  │     │             │
                        └─────────────────────────────────────┘     └─────────────┘
                                        │
                                        ▼
                        ┌─────────────────────────────┐
                        │  Docker Network Control     │
                        │  (disconnect/connect)       │
                        └─────────────────────────────┘
```

### Components

| Service | Description | Port |
|---------|-------------|------|
| `opw` | Official Datadog Observability Pipelines Worker | 8282 (HTTP), 8686 (API) |
| `log-generator` | Generates realistic JSON logs | - |

## 🚀 Quick Start

### Prerequisites

- Docker and Docker Compose
- A Datadog API key
- `bc` installed (for the status script)

### 1. Configuration

```bash
cd /path/to/op-buffering-demo

# Copy the environment template
cp env.example .env

# Edit and add your Datadog API key
nano .env
```

Minimal `.env` content:
```bash
DD_API_KEY=your_api_key_here
DD_SITE=datadoghq.com   # or datadoghq.eu for EU
```

### 2. (Optional) Create a pipeline in the Datadog UI

For full integration with the Datadog UI:

1. Go to [Observability Pipelines](https://app.datadoghq.com/observability-pipelines)
2. Create a new pipeline with:
   - **Source**: HTTP Server
   - **Destination**: Datadog Logs
3. Copy the `Pipeline ID` to your `.env`:
   ```bash
   DD_OP_PIPELINE_ID=your_pipeline_id
   ```

> **Note**: Without `DD_OP_PIPELINE_ID`, the worker will use the local configuration `opw/pipeline.yaml`.

### 3. Make scripts executable

```bash
chmod +x scripts/network-control.sh
```

### 4. Start the demo

```bash
# Start all services
make up

# View logs
make logs
```

### 5. Run the demo scenario

```bash
# Run the complete guided scenario
make demo
```

## 📊 Demo Scenarios

### Main Scenario: Network Disconnection

```bash
# Terminal 1: Follow OPW logs
make logs

# Terminal 2: Monitor buffer in real-time
make buffer

# Terminal 3: Run the scenario
make demo
```

This scenario:
1. ✅ Shows initial status (logs being sent to Datadog)
2. 🔌 Disconnects network to Datadog
3. ⏳ Waits while logs accumulate in the disk buffer
4. 🔄 Reconnects network
5. 📤 Buffer automatically flushes to Datadog

### Manual Commands

```bash
# View status
make status

# Cut network
make disconnect

# Watch buffer grow...
make buffer

# Restore network
make reconnect
```

## ⚙️ Disk Buffering Configuration

Buffering is configured in `opw/pipeline.yaml`:

```yaml
sinks:
  datadog_logs:
    buffer:
      # Type: memory or disk
      # 'disk' persists logs even if the worker restarts
      type: disk
      
      # Maximum buffer size (5GB by default)
      # With ~1KB/log, can store ~5 million logs
      max_size: 5368709120
      
      # Behavior when buffer is full:
      # - block: stop accepting (backpressure) - RECOMMENDED
      # - drop_newest: discard new logs
      when_full: block
```

### Environment Variables

| Variable | Description | Default |
|----------|-------------|---------|
| `DD_API_KEY` | Datadog API key (required) | - |
| `DD_SITE` | Datadog site | `datadoghq.com` |
| `DD_OP_PIPELINE_ID` | Datadog UI pipeline ID (optional) | - |
| `DD_OP_BUFFER_TYPE` | Buffer type (`memory` or `disk`) | `disk` |
| `DD_OP_BUFFER_MAX_SIZE` | Max size in bytes | `5368709120` (5GB) |
| `LOGS_PER_SECOND` | Log generation rate | `50` |

## 🔍 Available Commands

### Makefile

```bash
make help         # Show help
make up           # Start the demo
make down         # Stop the demo
make clean        # Remove everything (including volumes)
make logs         # Follow logs
make status       # Show network and buffer status
make disconnect   # Cut network to Datadog
make reconnect    # Restore network to Datadog
make buffer       # Monitor buffer in real-time
make demo         # Run the complete scenario
make health       # Check OPW health
make metrics      # Show OPW metrics
```

## 🔎 Verify in Datadog

1. Go to **Logs** > **Explorer**
2. Filter by:
   - `source:opw-buffering-demo`
   - `service:opw-demo-service`
   - `@opw.pipeline:buffering-demo`
3. Observe logs arriving after reconnection

If you configured a `DD_OP_PIPELINE_ID`, you can also monitor the pipeline in the [Observability Pipelines UI](https://app.datadoghq.com/observability-pipelines).

## 📁 Project Structure

```
op-buffering-demo/
├── docker-compose.yml      # Orchestration with official OPW image
├── env.example             # Configuration template
├── README.md               # This file
├── Makefile                # Simplified commands
├── requirements.txt        # Python dependencies for standalone scripts
├── direct_to_datadog.py    # Send logs directly to Datadog (bypass OPW)
├── opw/
│   └── pipeline.yaml       # Pipeline configuration with buffering
├── log-generator/
│   ├── Dockerfile          # Python generator image
│   ├── generator.py        # Log generation script
│   └── requirements.txt    # Python dependencies
└── scripts/
    └── network-control.sh  # Network control script
```

## 🧪 Direct Log Sender (Standalone Script)

The `direct_to_datadog.py` script sends logs directly to Datadog's HTTP intake API, **bypassing the OPW**. This is useful for:

- Testing log generation without Docker
- Comparing behavior with vs. without the OPW pipeline
- Quick validation of Datadog connectivity

### Prerequisites

```bash
# Create and activate a virtual environment
python3 -m venv venv
source venv/bin/activate

# Install dependencies
pip install -r requirements.txt
```

### Usage

```bash
# Set required environment variables
export DD_API_KEY=your_api_key
export DD_SITE=datadoghq.com  # or datadoghq.eu

# Run for 10 seconds (default)
python3 direct_to_datadog.py

# Customize duration and rate
DURATION_SECONDS=30 LOGS_PER_SECOND=5 python3 direct_to_datadog.py
```

### Environment Variables

| Variable | Description | Default |
|----------|-------------|---------|
| `DD_API_KEY` | Datadog API key (required) | - |
| `DD_SITE` | Datadog site | `datadoghq.com` |
| `DURATION_SECONDS` | How long to send logs | `10` |
| `LOGS_PER_SECOND` | Log generation rate | `10` |

### Output Example

```
╔════════════════════════════════════════════════════════════╗
║   Direct Log Sender to Datadog                             ║
╚════════════════════════════════════════════════════════════╝

📊 Configuration:
   • Datadog Site: datadoghq.com
   • Endpoint: https://http-intake.logs.datadoghq.com/api/v2/logs
   • Duration: 10 seconds
   • Rate: 10 logs/second
   • API Key: d0f820f9...0002

🚀 Starting log generation for 10 seconds...

📤 [1] 2026-02-06T15:30:12.456Z INFO Successfully completed authenticate
   ✅ Sent successfully
📤 [2] 2026-02-06T15:30:12.556Z ERROR Connection timeout after 30000ms
   ✅ Sent successfully
...

╔════════════════════════════════════════════════════════════╗
║   📊 Final Statistics                                      ║
╚════════════════════════════════════════════════════════════╝
   • Total logs sent: 100
   • Total logs failed: 0
   • Duration: 10.0s
   • Actual rate: 10.0 logs/s

🔍 Check your logs in Datadog:
   Filter by: ddsource:python app_name:dd-direct
```

### Filtering in Datadog

Logs sent via this script can be filtered with:
- `app_name:log-generator`
- `app_name:dd-direct`

## 🐛 Troubleshooting

### OPW won't start

```bash
# Check logs
docker-compose logs opw

# Verify API key is valid
echo $DD_API_KEY
```

### Logs aren't arriving in Datadog

1. Check Datadog site: `DD_SITE` must match your organization
2. Check connectivity: `make status`
3. Check metrics: `make metrics`

### Buffer isn't filling up

The buffer only starts filling when the connection to Datadog fails:
```bash
make disconnect
# Wait a few seconds
make status
```

### Complete reset

```bash
make clean
make up
```

## 📚 Resources

- [Observability Pipelines Documentation](https://docs.datadoghq.com/observability_pipelines/)
- [OPW Configuration](https://docs.datadoghq.com/observability_pipelines/setup/)
- [Buffering Architecture](https://docs.datadoghq.com/observability_pipelines/architecture/)
- [OPW Docker Image](https://hub.docker.com/r/datadog/observability-pipelines-worker)

## 💡 Key Demo Points

| Feature | Value |
|---------|-------|
| **Buffer type** | Disk (persistent) |
| **Max size** | 5GB (configurable) |
| **Behavior** | Block (backpressure, zero loss) |
| **Persistence** | Survives worker restarts |
| **Image** | `datadog/observability-pipelines-worker:2.13.2` |

### What the demo shows

1. **Resilience**: Logs are never lost thanks to disk buffering
2. **Persistence**: Buffer survives even if the container restarts
3. **Backpressure**: System slows down gracefully rather than losing data
4. **Observability**: Metrics allow monitoring buffer state
5. **Datadog Integration**: Real official OPW with all its features
