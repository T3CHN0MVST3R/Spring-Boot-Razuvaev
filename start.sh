#!/bin/bash

echo "==================================="
echo "Hotel Booking System - Start Script"
echo "==================================="
echo ""

echo "Step 1: Building and starting all services..."
docker compose down -v
docker compose up --build -d

echo ""
echo "Step 2: Waiting for Eureka to start (60 seconds)..."
sleep 60

echo ""
echo "Step 3: Starting remaining services manually..."
docker start hotel-service booking-service api-gateway 2>/dev/null

echo ""
echo "Step 4: Waiting for all services to register (60 seconds)..."
sleep 60

echo ""
echo "==================================="
echo "Services Status:"
echo "==================================="
docker ps --filter "name=hotel" --filter "name=booking" --filter "name=eureka" --filter "name=api-gateway" --format "table {{.Names}}\t{{.Status}}\t{{.Ports}}"

echo ""
echo "==================================="
echo "Service URLs:"
echo "==================================="
echo "Eureka Dashboard: http://localhost:8761"
echo "API Gateway:      http://localhost:8080"
echo "Hotel Service:    http://localhost:8082"
echo "Booking Service:  http://localhost:8081"
echo ""
echo "To run E2E tests, wait 1 minute then execute:"
echo "./test-e2e.sh"
echo ""
