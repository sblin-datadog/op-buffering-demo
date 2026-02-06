#!/usr/bin/env python3
"""
Direct Log Sender to Datadog

This script uses the log generator to create logs and sends them
directly to the Datadog platform (bypassing the OPW).
Useful for testing and comparison with the OPW pipeline.
"""

import os
import sys
import json
import time
import requests

# Add log-generator to path to import generator module
sys.path.insert(0, os.path.join(os.path.dirname(__file__), 'log-generator'))
from generator import generate_log_entry, generate_batch

# Configuration
DD_API_KEY = os.getenv('DD_API_KEY', '')
DD_SITE = os.getenv('DD_SITE', 'datadoghq.com')
DURATION_SECONDS = int(os.getenv('DURATION_SECONDS', '10'))
LOGS_PER_SECOND = int(os.getenv('LOGS_PER_SECOND', '10'))

# Datadog Logs API endpoint
DD_LOGS_ENDPOINT = f"https://http-intake.logs.{DD_SITE}/api/v2/logs"


def send_log_to_datadog(log: dict, session: requests.Session) -> bool:
    """Send a single log entry directly to Datadog."""
    try:
        response = session.post(
            DD_LOGS_ENDPOINT,
            headers={
                'Accept': 'application/json',
                'Content-Type': 'application/json',
                'DD-API-KEY': DD_API_KEY
            },
            json=log,
            timeout=10
        )
        return response.status_code in [200, 202, 204]
    except Exception as e:
        print(f"❌ Error sending log: {e}")
        return False


def send_batch_to_datadog(logs: list, session: requests.Session) -> bool:
    """Send a batch of logs directly to Datadog."""
    try:
        response = session.post(
            DD_LOGS_ENDPOINT,
            headers={
                'Accept': 'application/json',
                'Content-Type': 'application/json',
                'DD-API-KEY': DD_API_KEY
            },
            json=logs,
            timeout=10
        )
        return response.status_code in [200, 202, 204]
    except Exception as e:
        print(f"❌ Error sending batch: {e}")
        return False


def main():
    """Main function to send logs directly to Datadog for a specified duration."""
    
    # Validate configuration
    if not DD_API_KEY:
        print("❌ Error: DD_API_KEY environment variable is not set")
        print("   Export it with: export DD_API_KEY=your_api_key")
        sys.exit(1)
    
    print("╔════════════════════════════════════════════════════════════╗")
    print("║   Direct Log Sender to Datadog                             ║")
    print("╚════════════════════════════════════════════════════════════╝")
    print("")
    print(f"📊 Configuration:")
    print(f"   • Datadog Site: {DD_SITE}")
    print(f"   • Endpoint: {DD_LOGS_ENDPOINT}")
    print(f"   • Duration: {DURATION_SECONDS} seconds")
    print(f"   • Rate: {LOGS_PER_SECOND} logs/second")
    print(f"   • API Key: {DD_API_KEY[:8]}...{DD_API_KEY[-4:]}")
    print("")
    
    session = requests.Session()
    
    # Statistics
    total_sent = 0
    total_failed = 0
    start_time = time.time()
    
    # Calculate timing
    interval = 1.0 / LOGS_PER_SECOND if LOGS_PER_SECOND > 0 else 1.0
    
    print(f"🚀 Starting log generation for {DURATION_SECONDS} seconds...")
    print("")
    
    try:
        while (time.time() - start_time) < DURATION_SECONDS:
            batch_start = time.time()
            
            # Generate a log entry
            log = generate_log_entry()
            
            # Update app_name tag to dd-direct
            if 'ddtags' in log and isinstance(log['ddtags'], list):
                log['ddtags'] = [tag if not tag.startswith('app_name:') else 'app_name:dd-direct' for tag in log['ddtags']]
            
            # Display the log being sent
            print(f"📤 [{total_sent + 1}] {log.get('message', 'No message')[:80]}")
            
            # Send to Datadog
            success = send_log_to_datadog(log, session)
            
            if success:
                total_sent += 1
                print(f"   ✅ Sent successfully")
            else:
                total_failed += 1
                print(f"   ❌ Failed to send")
            
            # Sleep to maintain rate
            elapsed = time.time() - batch_start
            sleep_time = max(0, interval - elapsed)
            if sleep_time > 0:
                time.sleep(sleep_time)
                
    except KeyboardInterrupt:
        print("\n⚠️  Interrupted by user")
    
    # Final statistics
    elapsed = time.time() - start_time
    print("")
    print("╔════════════════════════════════════════════════════════════╗")
    print("║   📊 Final Statistics                                      ║")
    print("╚════════════════════════════════════════════════════════════╝")
    print(f"   • Total logs sent: {total_sent}")
    print(f"   • Total logs failed: {total_failed}")
    print(f"   • Duration: {elapsed:.1f}s")
    print(f"   • Actual rate: {total_sent / elapsed if elapsed > 0 else 0:.1f} logs/s")
    print("")
    print(f"🔍 Check your logs in Datadog:")
    print(f"   Filter by: ddsource:python")
    print("")


if __name__ == '__main__':
    main()

