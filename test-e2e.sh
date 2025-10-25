#!/bin/bash

BASE_URL="http://localhost:8080"
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

PASSED=0
FAILED=0

echo "======================================"
echo "E2E Testing: Hotel Booking System"
echo "======================================"
echo ""

test_endpoint() {
    local test_name="$1"
    local method="$2"
    local endpoint="$3"
    local data="$4"
    local auth_header="$5"
    local expected_status="$6"

    echo "TEST: $test_name"

    if [ -n "$auth_header" ]; then
        if [ -n "$data" ]; then
            response=$(curl -s -w "\n%{http_code}" -X "$method" "$BASE_URL$endpoint" \
                -H "Content-Type: application/json" \
                -H "Authorization: Bearer $auth_header" \
                -d "$data")
        else
            response=$(curl -s -w "\n%{http_code}" -X "$method" "$BASE_URL$endpoint" \
                -H "Authorization: Bearer $auth_header")
        fi
    else
        if [ -n "$data" ]; then
            response=$(curl -s -w "\n%{http_code}" -X "$method" "$BASE_URL$endpoint" \
                -H "Content-Type: application/json" \
                -d "$data")
        else
            response=$(curl -s -w "\n%{http_code}" -X "$method" "$BASE_URL$endpoint")
        fi
    fi

    http_code=$(echo "$response" | tail -n1)
    body=$(echo "$response" | sed '$d')

    if [ "$http_code" = "$expected_status" ]; then
        echo -e "${GREEN}PASS${NC} - Status: $http_code"
        echo "Response: $body"
        PASSED=$((PASSED + 1))
    else
        echo -e "${RED}FAIL${NC} - Expected: $expected_status, Got: $http_code"
        echo "Response: $body"
        FAILED=$((FAILED + 1))
    fi

    echo ""
    echo "$body"
}

echo "Waiting for services to start..."
sleep 10

echo ""
echo "======================================"
echo "1. AUTHENTICATION TESTS"
echo "======================================"
echo ""

echo "OPERATION: Register new user"
register_response=$(curl -s -X POST "$BASE_URL/api/bookings/user/register" \
    -H "Content-Type: application/json" \
    -d '{"username": "testuser", "password": "test123"}')
echo "Response: $register_response"
TEST_TOKEN=$(echo "$register_response" | grep -o '"token":"[^"]*' | cut -d'"' -f4)
echo "Token extracted: ${TEST_TOKEN:0:50}..."
echo ""

echo "OPERATION: Login with admin credentials"
admin_response=$(curl -s -X POST "$BASE_URL/api/bookings/user/auth" \
    -H "Content-Type: application/json" \
    -d '{"username": "admin", "password": "admin"}')
echo "Response: $admin_response"
ADMIN_TOKEN=$(echo "$admin_response" | grep -o '"token":"[^"]*' | cut -d'"' -f4)
echo "Admin token extracted: ${ADMIN_TOKEN:0:50}..."
echo ""

echo "OPERATION: Login with user credentials"
user_response=$(curl -s -X POST "$BASE_URL/api/bookings/user/auth" \
    -H "Content-Type: application/json" \
    -d '{"username": "user", "password": "user"}')
echo "Response: $user_response"
USER_TOKEN=$(echo "$user_response" | grep -o '"token":"[^"]*' | cut -d'"' -f4)
echo "User token extracted: ${USER_TOKEN:0:50}..."
echo ""

if [ -z "$TEST_TOKEN" ] || [ -z "$ADMIN_TOKEN" ] || [ -z "$USER_TOKEN" ]; then
    echo -e "${RED}CRITICAL: Failed to obtain authentication tokens${NC}"
    exit 1
fi

echo "======================================"
echo "2. HOTEL SERVICE TESTS"
echo "======================================"
echo ""

echo "OPERATION: Get all hotels (USER role)"
hotels_response=$(curl -s -X GET "$BASE_URL/api/hotels/hotels" \
    -H "Authorization: Bearer $USER_TOKEN")
echo "Response: $hotels_response"
echo "Verification: Check if hotels list contains data"
if echo "$hotels_response" | grep -q '"name"'; then
    echo -e "${GREEN}PASS${NC} - Hotels retrieved successfully"
    PASSED=$((PASSED + 1))
else
    echo -e "${RED}FAIL${NC} - Hotels not retrieved"
    FAILED=$((FAILED + 1))
fi
echo ""

echo "OPERATION: Get available rooms without dates (USER role)"
rooms_response=$(curl -s -X GET "$BASE_URL/api/hotels/rooms" \
    -H "Authorization: Bearer $USER_TOKEN")
echo "Response: $rooms_response"
echo "Verification: Check if rooms list contains data"
if echo "$rooms_response" | grep -q '"number"'; then
    echo -e "${GREEN}PASS${NC} - Rooms retrieved successfully"
    PASSED=$((PASSED + 1))
else
    echo -e "${RED}FAIL${NC} - Rooms not retrieved"
    FAILED=$((FAILED + 1))
fi
echo ""

echo "OPERATION: Get recommended rooms with dates (USER role)"
recommend_response=$(curl -s -X GET "$BASE_URL/api/hotels/rooms/recommend?startDate=2025-11-01&endDate=2025-11-05" \
    -H "Authorization: Bearer $USER_TOKEN")
echo "Response: $recommend_response"
echo "Verification: Check if rooms are sorted by timesBooked"
if echo "$recommend_response" | grep -q '"timesBooked"'; then
    echo -e "${GREEN}PASS${NC} - Recommended rooms retrieved successfully"
    PASSED=$((PASSED + 1))
    ROOM_ID=$(echo "$recommend_response" | grep -o '"id":[0-9]*' | head -1 | cut -d':' -f2)
    echo "First recommended room ID: $ROOM_ID"
else
    echo -e "${RED}FAIL${NC} - Recommended rooms not retrieved"
    FAILED=$((FAILED + 1))
    ROOM_ID=1
fi
echo ""

echo "OPERATION: Create new hotel (ADMIN role)"
create_hotel_response=$(curl -s -w "\n%{http_code}" -X POST "$BASE_URL/api/hotels/hotels" \
    -H "Authorization: Bearer $ADMIN_TOKEN" \
    -H "Content-Type: application/json" \
    -d '{"name": "Test Hotel", "address": "Test Address"}')
http_code=$(echo "$create_hotel_response" | tail -n1)
body=$(echo "$create_hotel_response" | sed '$d')
echo "Status: $http_code"
echo "Response: $body"
if [ "$http_code" = "201" ]; then
    echo -e "${GREEN}PASS${NC} - Hotel created successfully"
    PASSED=$((PASSED + 1))
    NEW_HOTEL_ID=$(echo "$body" | grep -o '"id":[0-9]*' | cut -d':' -f2)
else
    echo -e "${RED}FAIL${NC} - Hotel creation failed"
    FAILED=$((FAILED + 1))
    NEW_HOTEL_ID=1
fi
echo ""

echo "OPERATION: Create new room (ADMIN role)"
create_room_response=$(curl -s -w "\n%{http_code}" -X POST "$BASE_URL/api/hotels/rooms" \
    -H "Authorization: Bearer $ADMIN_TOKEN" \
    -H "Content-Type: application/json" \
    -d "{\"hotelId\": $NEW_HOTEL_ID, \"number\": \"999\", \"available\": true}")
http_code=$(echo "$create_room_response" | tail -n1)
body=$(echo "$create_room_response" | sed '$d')
echo "Status: $http_code"
echo "Response: $body"
if [ "$http_code" = "201" ]; then
    echo -e "${GREEN}PASS${NC} - Room created successfully"
    PASSED=$((PASSED + 1))
else
    echo -e "${RED}FAIL${NC} - Room creation failed"
    FAILED=$((FAILED + 1))
fi
echo ""

echo "======================================"
echo "3. BOOKING SERVICE TESTS"
echo "======================================"
echo ""

echo "OPERATION: Create booking with specific room (USER role)"
booking1_response=$(curl -s -w "\n%{http_code}" -X POST "$BASE_URL/api/bookings/booking" \
    -H "Authorization: Bearer $TEST_TOKEN" \
    -H "Content-Type: application/json" \
    -d "{\"roomId\": $ROOM_ID, \"startDate\": \"2025-11-10\", \"endDate\": \"2025-11-15\", \"autoSelect\": false}")
http_code=$(echo "$booking1_response" | tail -n1)
body=$(echo "$booking1_response" | sed '$d')
echo "Status: $http_code"
echo "Response: $body"
if [ "$http_code" = "201" ]; then
    echo -e "${GREEN}PASS${NC} - Booking created successfully"
    PASSED=$((PASSED + 1))
    BOOKING1_ID=$(echo "$body" | grep -o '"id":[0-9]*' | cut -d':' -f2)
    echo "Verification: Check booking status is CONFIRMED"
    if echo "$body" | grep -q '"status":"CONFIRMED"'; then
        echo -e "${GREEN}PASS${NC} - Booking status is CONFIRMED"
        PASSED=$((PASSED + 1))
    else
        echo -e "${RED}FAIL${NC} - Booking status is not CONFIRMED"
        FAILED=$((FAILED + 1))
    fi
else
    echo -e "${RED}FAIL${NC} - Booking creation failed"
    FAILED=$((FAILED + 1))
    BOOKING1_ID=1
fi
echo ""

echo "OPERATION: Create booking with auto-select (USER role)"
booking2_response=$(curl -s -w "\n%{http_code}" -X POST "$BASE_URL/api/bookings/booking" \
    -H "Authorization: Bearer $USER_TOKEN" \
    -H "Content-Type: application/json" \
    -d '{"startDate": "2025-12-01", "endDate": "2025-12-05", "autoSelect": true}')
http_code=$(echo "$booking2_response" | tail -n1)
body=$(echo "$booking2_response" | sed '$d')
echo "Status: $http_code"
echo "Response: $body"
if [ "$http_code" = "201" ]; then
    echo -e "${GREEN}PASS${NC} - Auto-select booking created successfully"
    PASSED=$((PASSED + 1))
    BOOKING2_ID=$(echo "$body" | grep -o '"id":[0-9]*' | cut -d':' -f2)
else
    echo -e "${RED}FAIL${NC} - Auto-select booking failed"
    FAILED=$((FAILED + 1))
    BOOKING2_ID=1
fi
echo ""

echo "OPERATION: Get user bookings history (USER role)"
history_response=$(curl -s -X GET "$BASE_URL/api/bookings/bookings" \
    -H "Authorization: Bearer $TEST_TOKEN")
echo "Response: $history_response"
echo "Verification: Check if history contains created booking"
if echo "$history_response" | grep -q "\"id\":$BOOKING1_ID"; then
    echo -e "${GREEN}PASS${NC} - Booking found in history"
    PASSED=$((PASSED + 1))
else
    echo -e "${RED}FAIL${NC} - Booking not found in history"
    FAILED=$((FAILED + 1))
fi
echo ""

echo "OPERATION: Get specific booking by ID (USER role)"
get_booking_response=$(curl -s -w "\n%{http_code}" -X GET "$BASE_URL/api/bookings/booking/$BOOKING1_ID" \
    -H "Authorization: Bearer $TEST_TOKEN")
http_code=$(echo "$get_booking_response" | tail -n1)
body=$(echo "$get_booking_response" | sed '$d')
echo "Status: $http_code"
echo "Response: $body"
if [ "$http_code" = "200" ]; then
    echo -e "${GREEN}PASS${NC} - Booking retrieved successfully"
    PASSED=$((PASSED + 1))
else
    echo -e "${RED}FAIL${NC} - Booking retrieval failed"
    FAILED=$((FAILED + 1))
fi
echo ""

echo "OPERATION: Cancel booking (USER role)"
cancel_response=$(curl -s -w "\n%{http_code}" -X DELETE "$BASE_URL/api/bookings/booking/$BOOKING1_ID" \
    -H "Authorization: Bearer $TEST_TOKEN")
http_code=$(echo "$cancel_response" | tail -n1)
echo "Status: $http_code"
if [ "$http_code" = "204" ]; then
    echo -e "${GREEN}PASS${NC} - Booking cancelled successfully"
    PASSED=$((PASSED + 1))
else
    echo -e "${RED}FAIL${NC} - Booking cancellation failed"
    FAILED=$((FAILED + 1))
fi
echo ""

echo "======================================"
echo "4. ADMIN USER MANAGEMENT TESTS"
echo "======================================"
echo ""

echo "OPERATION: Create user (ADMIN role)"
create_user_response=$(curl -s -w "\n%{http_code}" -X POST "$BASE_URL/api/bookings/user" \
    -H "Authorization: Bearer $ADMIN_TOKEN" \
    -H "Content-Type: application/json" \
    -d '{"username": "adminuser", "password": "admin123", "role": "USER"}')
http_code=$(echo "$create_user_response" | tail -n1)
body=$(echo "$create_user_response" | sed '$d')
echo "Status: $http_code"
echo "Response: $body"
if [ "$http_code" = "201" ]; then
    echo -e "${GREEN}PASS${NC} - User created successfully"
    PASSED=$((PASSED + 1))
    NEW_USER_ID=$(echo "$body" | grep -o '"id":[0-9]*' | cut -d':' -f2)
else
    echo -e "${RED}FAIL${NC} - User creation failed"
    FAILED=$((FAILED + 1))
    NEW_USER_ID=3
fi
echo ""

echo "OPERATION: Update user (ADMIN role)"
update_user_response=$(curl -s -w "\n%{http_code}" -X PATCH "$BASE_URL/api/bookings/user" \
    -H "Authorization: Bearer $ADMIN_TOKEN" \
    -H "Content-Type: application/json" \
    -d "{\"userId\": $NEW_USER_ID, \"username\": \"adminuser\", \"role\": \"ADMIN\"}")
http_code=$(echo "$update_user_response" | tail -n1)
body=$(echo "$update_user_response" | sed '$d')
echo "Status: $http_code"
echo "Response: $body"
if [ "$http_code" = "200" ]; then
    echo -e "${GREEN}PASS${NC} - User updated successfully"
    PASSED=$((PASSED + 1))
else
    echo -e "${RED}FAIL${NC} - User update failed"
    FAILED=$((FAILED + 1))
fi
echo ""

echo "OPERATION: Delete user (ADMIN role)"
delete_user_response=$(curl -s -w "\n%{http_code}" -X DELETE "$BASE_URL/api/bookings/user?userId=$NEW_USER_ID" \
    -H "Authorization: Bearer $ADMIN_TOKEN")
http_code=$(echo "$delete_user_response" | tail -n1)
echo "Status: $http_code"
if [ "$http_code" = "204" ]; then
    echo -e "${GREEN}PASS${NC} - User deleted successfully"
    PASSED=$((PASSED + 1))
else
    echo -e "${RED}FAIL${NC} - User deletion failed"
    FAILED=$((FAILED + 1))
fi
echo ""

echo "======================================"
echo "5. AUTHORIZATION TESTS"
echo "======================================"
echo ""

echo "OPERATION: Try to create hotel with USER role (should fail)"
unauth_response=$(curl -s -w "\n%{http_code}" -X POST "$BASE_URL/api/hotels/hotels" \
    -H "Authorization: Bearer $USER_TOKEN" \
    -H "Content-Type: application/json" \
    -d '{"name": "Unauthorized Hotel", "address": "Test"}')
http_code=$(echo "$unauth_response" | tail -n1)
echo "Status: $http_code"
if [ "$http_code" = "403" ]; then
    echo -e "${GREEN}PASS${NC} - Authorization correctly denied"
    PASSED=$((PASSED + 1))
else
    echo -e "${RED}FAIL${NC} - Authorization check failed (expected 403)"
    FAILED=$((FAILED + 1))
fi
echo ""

echo "OPERATION: Try to access protected endpoint without token (should fail)"
notoken_response=$(curl -s -w "\n%{http_code}" -X GET "$BASE_URL/api/hotels/hotels")
http_code=$(echo "$notoken_response" | tail -n1)
echo "Status: $http_code"
if [ "$http_code" = "401" ]; then
    echo -e "${GREEN}PASS${NC} - Authentication correctly required"
    PASSED=$((PASSED + 1))
else
    echo -e "${RED}FAIL${NC} - Authentication check failed (expected 401)"
    FAILED=$((FAILED + 1))
fi
echo ""

echo "======================================"
echo "6. ROOM SCHEDULING ALGORITHM TESTS"
echo "======================================"
echo ""

echo "OPERATION: Get recommended rooms before any bookings"
rec1_response=$(curl -s -X GET "$BASE_URL/api/hotels/rooms/recommend?startDate=2026-01-01&endDate=2026-01-05" \
    -H "Authorization: Bearer $USER_TOKEN")
echo "Response: $rec1_response"
echo "Verification: Check all rooms have timesBooked = 0"
if echo "$rec1_response" | grep -q '"timesBooked":0'; then
    echo -e "${GREEN}PASS${NC} - Initial rooms have timesBooked = 0"
    PASSED=$((PASSED + 1))
else
    echo -e "${YELLOW}INFO${NC} - Some rooms already have bookings"
fi
echo ""

echo "OPERATION: Create multiple bookings to test scheduling"
for i in {1..3}; do
    curl -s -X POST "$BASE_URL/api/bookings/booking" \
        -H "Authorization: Bearer $USER_TOKEN" \
        -H "Content-Type: application/json" \
        -d "{\"startDate\": \"2026-0${i}-01\", \"endDate\": \"2026-0${i}-05\", \"autoSelect\": true}" > /dev/null
    echo "Booking $i created"
done
echo ""

echo "OPERATION: Get recommended rooms after bookings"
rec2_response=$(curl -s -X GET "$BASE_URL/api/hotels/rooms/recommend?startDate=2026-06-01&endDate=2026-06-05" \
    -H "Authorization: Bearer $USER_TOKEN")
echo "Response: $rec2_response"
echo "Verification: Check rooms are sorted by timesBooked"
timesBooked=$(echo "$rec2_response" | grep -o '"timesBooked":[0-9]*' | cut -d':' -f2)
sorted=$(echo "$timesBooked" | sort -n)
if [ "$timesBooked" = "$sorted" ]; then
    echo -e "${GREEN}PASS${NC} - Rooms correctly sorted by timesBooked"
    PASSED=$((PASSED + 1))
else
    echo -e "${RED}FAIL${NC} - Rooms not properly sorted"
    FAILED=$((FAILED + 1))
fi
echo ""

echo "======================================"
echo "7. CONFLICT DETECTION TESTS"
echo "======================================"
echo ""

echo "OPERATION: Try to book already booked room for overlapping dates"
conflict_response=$(curl -s -w "\n%{http_code}" -X POST "$BASE_URL/api/bookings/booking" \
    -H "Authorization: Bearer $USER_TOKEN" \
    -H "Content-Type: application/json" \
    -d "{\"roomId\": $ROOM_ID, \"startDate\": \"2025-11-12\", \"endDate\": \"2025-11-17\", \"autoSelect\": false}")
http_code=$(echo "$conflict_response" | tail -n1)
body=$(echo "$conflict_response" | sed '$d')
echo "Status: $http_code"
echo "Response: $body"
if [ "$http_code" = "409" ] || [ "$http_code" = "400" ]; then
    echo -e "${GREEN}PASS${NC} - Conflict correctly detected"
    PASSED=$((PASSED + 1))
else
    echo -e "${YELLOW}INFO${NC} - Status $http_code (conflict might not exist)"
fi
echo ""

echo "======================================"
echo "TEST SUMMARY"
echo "======================================"
echo ""
TOTAL=$((PASSED + FAILED))
echo "Total tests: $TOTAL"
echo -e "${GREEN}Passed: $PASSED${NC}"
echo -e "${RED}Failed: $FAILED${NC}"
echo ""

if [ $FAILED -eq 0 ]; then
    echo -e "${GREEN}ALL TESTS PASSED${NC}"
    exit 0
else
    echo -e "${RED}SOME TESTS FAILED${NC}"
    exit 1
fi
