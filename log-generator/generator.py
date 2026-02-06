#!/usr/bin/env python3
"""
Log Generator for Observability Pipeline Buffering Demo

Generates realistic JSON logs at a configurable rate to test
disk buffering capabilities of the Observability Pipeline Worker.
"""

import os
import sys
import json
import time
import random
import signal
import logging
from datetime import datetime, timezone
from typing import List, Dict, Any
from concurrent.futures import ThreadPoolExecutor
import requests
from faker import Faker

# Configure logging
logging.basicConfig(
    level=logging.INFO,
    format='%(asctime)s - %(levelname)s - %(message)s'
)
logger = logging.getLogger(__name__)

# Initialize Faker for realistic data
fake = Faker()

# Configuration from environment variables
TARGET_URL = os.getenv('TARGET_URL', 'http://opw:8282')
LOGS_PER_SECOND = int(os.getenv('LOGS_PER_SECOND', '10'))
BATCH_SIZE = int(os.getenv('BATCH_SIZE', '100'))
LOG_TYPES = os.getenv('LOG_TYPES', 'info,warning,error,debug').split(',')

# Graceful shutdown
shutdown_requested = False

def signal_handler(signum, frame):
    global shutdown_requested
    logger.info("Shutdown signal received, finishing current batch...")
    shutdown_requested = True

signal.signal(signal.SIGTERM, signal_handler)
signal.signal(signal.SIGINT, signal_handler)


# Sample services and operations for realistic logs
SERVICES = [
    'user-service', 'payment-service', 'inventory-service',
    'notification-service', 'auth-service', 'api-gateway',
    'order-service', 'shipping-service', 'analytics-service'
]

OPERATIONS = [
    'create_user', 'process_payment', 'update_inventory',
    'send_notification', 'authenticate', 'validate_token',
    'create_order', 'track_shipment', 'generate_report',
    'fetch_data', 'cache_lookup', 'database_query'
]

HTTP_METHODS = ['GET', 'POST', 'PUT', 'DELETE', 'PATCH']
HTTP_STATUS_CODES = [200, 201, 204, 400, 401, 403, 404, 500, 502, 503]

ERROR_MESSAGES = [
    "Connection timeout after 30000ms",
    "Database connection pool exhausted",
    "Rate limit exceeded for user",
    "Invalid authentication token",
    "Resource not found",
    "Internal server error occurred",
    "Service temporarily unavailable",
    "Request payload too large",
    "Duplicate entry detected",
    "Permission denied for operation"
]


def get_timestamp() -> str:
    """Generate timestamp in format: 2026-02-05T13:06:17.168Z"""
    now = datetime.now(timezone.utc)
    return now.strftime('%Y-%m-%dT%H:%M:%S.') + f'{now.microsecond // 1000:03d}Z'


def generate_log_entry(log_type: str = None) -> Dict[str, Any]:
    """Generate a single realistic log entry."""
    if log_type is None:
        log_type = random.choice(LOG_TYPES)
    
    service = random.choice(SERVICES)
    operation = random.choice(OPERATIONS)
    timestamp = get_timestamp()
    
    # Base log structure
    log_entry = {
        "timestamp": timestamp,
        "ddsource": "python",
        "ddtags": [
            f"app_name:log-generator",
            f"filename:generator.py",
            f"region:{random.choice(['us-east-1', 'eu-west-1', 'ap-southeast-1'])}"
        ],
        "level": log_type.upper(),
        "service": service,
        "operation": operation,
        "trace_id": fake.uuid4(),
        "span_id": fake.hexify(text='^^^^^^^^^^^^^^^^'),
        "host": f"pod-{fake.hexify(text='^^^^')}.{service}",
        "env": random.choice(['production', 'staging', 'development']),
        "version": f"1.{random.randint(0, 9)}.{random.randint(0, 99)}",
    }
    
    # Add context based on log type
    if log_type.lower() == 'error':
        log_entry.update({
            "message": f"{timestamp} ERROR {random.choice(ERROR_MESSAGES)}",
            "error": {
                "type": random.choice(['TimeoutError', 'ConnectionError', 'ValidationError', 'AuthenticationError']),
                "stack_trace": f"at {operation} ({service}.py:line {random.randint(10, 500)})",
                "code": random.choice(['ERR001', 'ERR002', 'ERR003', 'ERR004', 'ERR005'])
            },
            "http": {
                "status_code": random.choice([400, 401, 403, 404, 500, 502, 503]),
                "method": random.choice(HTTP_METHODS),
                "url": f"/api/v1/{operation.replace('_', '/')}"
            }
        })
    elif log_type.lower() == 'warning':
        log_entry.update({
            "message": f"{timestamp} WARN High latency detected for {operation}",
            "metrics": {
                "duration_ms": random.randint(500, 5000),
                "threshold_ms": 500,
                "queue_size": random.randint(100, 1000)
            },
            "http": {
                "status_code": random.choice([200, 201, 204]),
                "method": random.choice(HTTP_METHODS),
                "url": f"/api/v1/{operation.replace('_', '/')}"
            }
        })
    elif log_type.lower() == 'debug':
        log_entry.update({
            "message": f"{timestamp} DEBUG Processing {operation} request",
            "request": {
                "id": fake.uuid4(),
                "user_id": fake.uuid4(),
                "payload_size_bytes": random.randint(100, 10000)
            },
            "cache": {
                "hit": random.choice([True, False]),
                "key": fake.md5()
            }
        })
    else:  # info
        log_entry.update({
            "message": f"{timestamp} INFO Successfully completed {operation}",
            "http": {
                "status_code": random.choice([200, 201, 204]),
                "method": random.choice(HTTP_METHODS),
                "url": f"/api/v1/{operation.replace('_', '/')}"
            },
            "metrics": {
                "duration_ms": random.randint(1, 200),
                "items_processed": random.randint(1, 1000)
            },
            "user": {
                "id": fake.uuid4(),
                "ip": fake.ipv4()
            }
        })
    
    # Add random tags
    # log_entry["tags"] = [
    #    f"service:{service}",
    #    f"operation:{operation}",
    #    f"region:{random.choice(['us-east-1', 'eu-west-1', 'ap-southeast-1'])}"
    #]
    
    return log_entry


def generate_batch(size: int) -> List[Dict[str, Any]]:
    """Generate a batch of log entries."""
    return [generate_log_entry() for _ in range(size)]


def send_logs(logs: List[Dict[str, Any]], session: requests.Session) -> bool:
    """Send logs to the OPW HTTP endpoint."""
    try:
        # Send each log as a separate request or batch them
        # Vector HTTP source expects newline-delimited JSON
        payload = '\n'.join(json.dumps(log) for log in logs)
        
        response = session.post(
            TARGET_URL,
            data=payload,
            headers={
                'Content-Type': 'application/json',
                'X-Request-Id': fake.uuid4()
            },
            timeout=30
        )
        
        if response.status_code in [200, 201, 202, 204]:
            return True
        else:
            logger.warning(f"Unexpected response: {response.status_code} - {response.text}")
            return False
            
    except requests.exceptions.ConnectionError as e:
        logger.error(f"Connection error (OPW may be buffering): {e}")
        return False
    except requests.exceptions.Timeout as e:
        logger.error(f"Request timeout (OPW may be overwhelmed): {e}")
        return False
    except Exception as e:
        logger.error(f"Unexpected error: {e}")
        return False


def main():
    """Main function to run the log generator."""
    logger.info("=" * 60)
    logger.info("Log Generator for OPW Buffering Demo")
    logger.info("=" * 60)
    logger.info(f"Target URL: {TARGET_URL}")
    logger.info(f"Logs per second: {LOGS_PER_SECOND}")
    logger.info(f"Batch size: {BATCH_SIZE}")
    logger.info(f"Log types: {LOG_TYPES}")
    logger.info("=" * 60)
    
    # Wait for OPW to be ready
    logger.info("Waiting for OPW to be ready...")
    session = requests.Session()
    
    for attempt in range(30):
        try:
            # Try to connect to OPW health endpoint
            response = session.get(f"{TARGET_URL.rsplit(':', 1)[0]}:8686/health", timeout=5)
            if response.status_code == 200:
                logger.info("OPW is ready!")
                break
        except Exception:
            pass
        
        if shutdown_requested:
            logger.info("Shutdown requested during startup")
            return
            
        logger.info(f"Waiting for OPW... (attempt {attempt + 1}/30)")
        time.sleep(2)
    else:
        logger.warning("OPW health check failed, proceeding anyway...")
    
    # Statistics
    total_sent = 0
    total_failed = 0
    start_time = time.time()
    
    # Calculate timing
    interval = 1.0 / LOGS_PER_SECOND if LOGS_PER_SECOND > 0 else 1.0
    logs_per_batch = min(BATCH_SIZE, max(1, LOGS_PER_SECOND))
    batch_interval = logs_per_batch * interval
    
    logger.info(f"Starting log generation: {logs_per_batch} logs every {batch_interval:.2f}s")
    
    try:
        while not shutdown_requested:
            batch_start = time.time()
            
            # Generate and send batch
            logs = generate_batch(logs_per_batch)
            success = send_logs(logs, session)
            
            if success:
                total_sent += len(logs)
            else:
                total_failed += len(logs)
            
            # Calculate and display statistics every 10 seconds
            elapsed = time.time() - start_time
            if int(elapsed) % 10 == 0 and int(elapsed) > 0:
                rate = total_sent / elapsed if elapsed > 0 else 0
                logger.info(
                    f"Stats: sent={total_sent}, failed={total_failed}, "
                    f"rate={rate:.1f}/s, elapsed={elapsed:.0f}s"
                )
            
            # Sleep to maintain rate
            batch_duration = time.time() - batch_start
            sleep_time = max(0, batch_interval - batch_duration)
            if sleep_time > 0:
                time.sleep(sleep_time)
                
    except KeyboardInterrupt:
        logger.info("Interrupted by user")
    
    # Final statistics
    elapsed = time.time() - start_time
    logger.info("=" * 60)
    logger.info("Final Statistics:")
    logger.info(f"  Total logs sent: {total_sent}")
    logger.info(f"  Total logs failed: {total_failed}")
    logger.info(f"  Total time: {elapsed:.1f}s")
    logger.info(f"  Average rate: {total_sent / elapsed if elapsed > 0 else 0:.1f} logs/s")
    logger.info("=" * 60)


if __name__ == '__main__':
    main()

