# Log Generator - Generates JSON logs at configurable rate
FROM python:3.11-slim

WORKDIR /app

# Install dependencies
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt

# Copy application code
COPY generator.py .

# Environment variables with defaults
ENV TARGET_URL=http://opw:8282
ENV LOGS_PER_SECOND=10
ENV BATCH_SIZE=100
ENV LOG_TYPES=info,warning,error,debug

# Run the generator
CMD ["python", "-u", "generator.py"]

