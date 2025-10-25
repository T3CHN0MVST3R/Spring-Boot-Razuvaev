# Микросервисная система бронирования отелей

**Выполнил**: Разуваев Денис

## Описание проекта

Проект представляет собой разработку REST API для системы бронирования отелей на базе Spring Boot с использованием микросервисной архитектуры.

Цель — создать распределённое приложение с несколькими сервисами, реализующими основные функции бронирования, управления гостиницами и маршрутизации запросов через API Gateway.

Особое внимание уделено:
* безопасной аутентификации и авторизации (JWT, роли: USER и ADMIN)
* реализации алгоритма планирования занятости номеров (на основе данных о бронированиях без применения продвинутых статистических методов)
* организации согласованности данных между сервисами через двухшаговое подтверждение с отменой при сбое

Проект позволяет закрепить знания по Spring Boot, Spring Cloud, REST API, JPA/Hibernate и продемонстрировать умение строить распределённые системы.

## Архитектура

Система построена на основе микросервисной архитектуры с использованием Spring Cloud. Все сервисы регистрируются в Eureka Server для динамического обнаружения, а клиентские запросы маршрутизируются через API Gateway.

### Архитектурные принципы

- **Разделение ответственности**: каждый сервис имеет четко определенную область ответственности
- **Независимое развертывание**: сервисы могут разворачиваться и масштабироваться независимо
- **Децентрализованное управление данными**: каждый сервис имеет собственную базу данных
- **Отказоустойчивость**: реализованы механизмы retry, timeout и circuit breaker
- **Безопасность**: JWT-токены проверяются на уровне Gateway и каждого сервиса

### Паттерны проектирования

1. **API Gateway Pattern**: единая точка входа для всех клиентских запросов
2. **Service Discovery Pattern**: динамическое обнаружение сервисов через Eureka
3. **Saga Pattern**: распределенная транзакция с компенсацией при сбое
4. **Circuit Breaker Pattern**: защита от каскадных сбоев
5. **Retry Pattern**: автоматическое повторение запросов при временных сбоях

## Компоненты системы

### 1. Eureka Server

**Порт**: 8761

Service Registry для динамического обнаружения сервисов. Все микросервисы регистрируются в Eureka при запуске и периодически отправляют heartbeat-сигналы.

**Основные функции**:
- Регистрация сервисов
- Мониторинг доступности сервисов
- Load balancing через service discovery

**Доступ**: http://localhost:8761

### 2. API Gateway

**Порт**: 8080

Единая точка входа для всех клиентских запросов. Обрабатывает маршрутизацию, аутентификацию и авторизацию.

**Основные функции**:
- Маршрутизация запросов к соответствующим микросервисам
- Проверка JWT-токенов
- Передача информации о пользователе в заголовках запросов
- Load balancing

**Маршруты**:
- `/api/bookings/**` → Booking Service
- `/api/hotels/**` → Hotel Service

### 3. Booking Service

**Порт**: 8081

Управление бронированиями и пользователями. Реализует аутентификацию, авторизацию и бизнес-логику создания бронирований.

**Основные функции**:
- Регистрация и аутентификация пользователей
- Генерация JWT-токенов
- Создание и управление бронированиями
- Интеграция с Hotel Service через Feign Client
- Реализация saga-паттерна для распределенных транзакций
- CRUD операции с пользователями (для администраторов)

**База данных**: H2 in-memory (bookingdb)

**Таблицы**:
- `users`: хранение пользователей (id, username, password, role)
- `bookings`: хранение бронирований (id, user_id, room_id, start_date, end_date, status, created_at)

### 4. Hotel Management Service

**Порт**: 8082

Управление отелями, номерами и их доступностью. Реализует алгоритм планирования занятости номеров.

**Основные функции**:
- CRUD операции с отелями и номерами
- Управление доступностью номеров
- Проверка конфликтов бронирований
- Рекомендации номеров на основе алгоритма равномерной загрузки
- Отслеживание статистики бронирований (times_booked)

**База данных**: H2 in-memory (hoteldb)

**Таблицы**:
- `hotels`: хранение отелей (id, name, address)
- `rooms`: хранение номеров (id, hotel_id, number, available, times_booked)
- `booking_slots`: временные блокировки номеров (id, room_id, booking_id, start_date, end_date, status)

## Технологии

- **Java 17**: основной язык программирования
- **Spring Boot 3.5.0**: фреймворк для создания микросервисов
- **Spring Cloud Gateway**: API Gateway
- **Spring Cloud Eureka**: Service Discovery
- **Spring Cloud OpenFeign**: декларативный HTTP-клиент для межсервисного взаимодействия
- **Spring Security**: безопасность и аутентификация
- **JWT (JJWT 0.12.3)**: JSON Web Tokens для аутентификации
- **Spring Data JPA**: работа с базами данных
- **H2 Database**: in-memory база данных для разработки и тестирования
- **Resilience4j**: реализация паттернов отказоустойчивости (retry, circuit breaker)
- **Lombok**: уменьшение boilerplate кода
- **MapStruct**: маппинг между DTO и Entity
- **SpringDoc OpenAPI**: документация API
- **Docker & Docker Compose**: контейнеризация и оркестрация

## Ключевые алгоритмы и паттерны

### 1. Алгоритм планирования занятости номеров

**Цель**: равномерное распределение бронирований между номерами для оптимальной загрузки.

**Реализация**:
- Каждый номер имеет счетчик `times_booked`, отражающий общее количество бронирований
- При запросе рекомендованных номеров система:
  1. Фильтрует номера, доступные на запрошенные даты
  2. Исключает номера с конфликтующими бронированиями
  3. Сортирует оставшиеся номера по `times_booked` (по возрастанию)
  4. При равенстве `times_booked` сортирует по ID
  5. Возвращает список для выбора

**Преимущества**:
- Равномерная загрузка номеров
- Снижение износа часто используемых номеров
- Простота и эффективность реализации

### 2. Saga-паттерн для распределенных транзакций

**Проблема**: необходимость обеспечить согласованность данных между Booking Service и Hotel Service без использования распределенных транзакций.

**Решение**: двухэтапная транзакция с компенсацией

**Этапы**:

1. **Шаг 1: Создание бронирования (Booking Service)**
   - Создается запись бронирования в статусе `PENDING`
   - Локальная транзакция фиксируется
   - Генерируется уникальный `bookingId`

2. **Шаг 2: Подтверждение доступности (Hotel Service)**
   - Booking Service отправляет запрос на подтверждение доступности номера
   - Hotel Service проверяет конфликты бронирований
   - При успехе:
     - Создается `booking_slot` в статусе `PENDING`
     - Инкрементируется `times_booked`
     - Возвращается успешный ответ
   - Booking Service обновляет статус на `CONFIRMED`
   - Hotel Service обновляет `booking_slot` на `CONFIRMED`

3. **Компенсация при сбое**:
   - Если Hotel Service недоступен или возвращает ошибку
   - Booking Service обновляет статус бронирования на `CANCELLED`
   - Отправляется запрос на освобождение слота (если был создан)
   - Hotel Service:
     - Обновляет статус `booking_slot` на `CANCELLED`
     - Декрементирует `times_booked`

**Обеспечение надежности**:
- **Retry**: до 3 попыток с экспоненциальной задержкой (2s, 4s, 8s)
- **Timeout**: 5 секунд на соединение и чтение
- **Circuit Breaker**: открывается при 50% неудачных запросов
- **Idempotency**: использование `bookingId` для предотвращения дубликатов

### 3. Идемпотентность операций

**Проблема**: при повторной доставке запросов (из-за retry) необходимо избежать создания дубликатов.

**Решение**:
- Каждое бронирование имеет уникальный `bookingId`
- Hotel Service проверяет существование `booking_slot` с данным `bookingId`
- При повторном запросе с тем же `bookingId` операция не выполняется повторно

## Безопасность

### JWT-аутентификация

**Срок действия токена**: 1 час

**Структура токена**:
```json
{
  "sub": "username",
  "roles": ["USER"],
  "iat": 1234567890,
  "exp": 1234571490
}
```

**Процесс аутентификации**:
1. Пользователь отправляет логин и пароль на `/api/bookings/user/auth`
2. Booking Service проверяет учетные данные
3. При успехе генерируется JWT-токен и возвращается клиенту
4. Клиент включает токен в заголовок `Authorization: Bearer <token>` для всех последующих запросов
5. API Gateway проверяет токен и извлекает информацию о пользователе
6. Информация передается в backend-сервисы через заголовки `X-User-Name` и `X-User-Roles`

### Разграничение ролей

**USER**:
- Просмотр отелей и номеров
- Создание собственных бронирований
- Просмотр истории своих бронирований
- Отмена собственных бронирований

**ADMIN**:
- Все права USER
- Создание, обновление, удаление пользователей
- Создание отелей и номеров
- Просмотр всех бронирований (через прямой доступ к БД)

### Предзаполненные учетные записи

**Администратор**:
- Username: `admin`
- Password: `admin`
- Role: `ADMIN`

**Обычный пользователь**:
- Username: `user`
- Password: `user`
- Role: `USER`

## Запуск проекта

### Предварительные требования

- Docker (версия 20.10 или выше)
- Docker Compose (версия 1.29 или выше)

**ВАЖНО**: Maven и Java НЕ требуются на локальной машине. Все сервисы собираются внутри Docker-контейнеров.

### Инструкция по запуску

1. **Клонировать репозиторий**:
```bash
git clone <repository-url>
cd Spring-Boot-Razuvaev
```

2. **Собрать и запустить все сервисы**:
```bash
docker-compose up --build
```

Эта команда:
- Соберет Docker-образы для всех сервисов
- Запустит контейнеры в правильном порядке (Eureka → Backend Services → Gateway)
- Создаст сеть для межсервисного взаимодействия

3. **Дождаться запуска всех сервисов**

Проверить логи можно командой:
```bash
docker-compose logs -f
```

Сервисы считаются запущенными, когда:
- Eureka Server показывает "Started EurekaServerApplication"
- Все сервисы зарегистрированы в Eureka
- API Gateway показывает "Started ApiGatewayApplication"

4. **Проверить работоспособность**

Сервисы будут доступны по адресам:
- **Eureka Dashboard**: http://localhost:8761
- **API Gateway**: http://localhost:8080
- **Booking Service**: http://localhost:8081
- **Hotel Service**: http://localhost:8082

### Остановка сервисов

```bash
docker-compose down
```

Для удаления данных и образов:
```bash
docker-compose down -v --rmi all
```

### Просмотр логов конкретного сервиса

```bash
docker-compose logs -f eureka-server
docker-compose logs -f api-gateway
docker-compose logs -f booking-service
docker-compose logs -f hotel-service
```

## API Endpoints

### Аутентификация (публичные)

#### Регистрация нового пользователя
```http
POST /api/bookings/user/register
Content-Type: application/json

{
  "username": "newuser",
  "password": "password123"
}
```

**Ответ**:
```json
{
  "token": "eyJhbGciOiJIUzI1NiIs...",
  "username": "newuser",
  "role": "USER"
}
```

#### Вход в систему
```http
POST /api/bookings/user/auth
Content-Type: application/json

{
  "username": "user",
  "password": "user"
}
```

**Ответ**:
```json
{
  "token": "eyJhbGciOiJIUzI1NiIs...",
  "username": "user",
  "role": "USER"
}
```

### Бронирования (USER, ADMIN)

**ВАЖНО**: Все запросы требуют заголовок `Authorization: Bearer <token>`

#### Создать бронирование с выбором номера
```http
POST /api/bookings/booking
Authorization: Bearer <token>
Content-Type: application/json

{
  "roomId": 1,
  "startDate": "2025-11-01",
  "endDate": "2025-11-05",
  "autoSelect": false
}
```

#### Создать бронирование с автоматическим подбором номера
```http
POST /api/bookings/booking
Authorization: Bearer <token>
Content-Type: application/json

{
  "startDate": "2025-11-01",
  "endDate": "2025-11-05",
  "autoSelect": true
}
```

**Ответ**:
```json
{
  "id": 1,
  "userId": 2,
  "roomId": 1,
  "startDate": "2025-11-01",
  "endDate": "2025-11-05",
  "status": "CONFIRMED",
  "createdAt": "2025-10-25T12:00:00"
}
```

#### Получить историю бронирований
```http
GET /api/bookings/bookings
Authorization: Bearer <token>
```

#### Получить конкретное бронирование
```http
GET /api/bookings/booking/1
Authorization: Bearer <token>
```

#### Отменить бронирование
```http
DELETE /api/bookings/booking/1
Authorization: Bearer <token>
```

### Отели и номера (USER, ADMIN)

#### Получить список всех отелей
```http
GET /api/hotels/hotels
Authorization: Bearer <token>
```

**Ответ**:
```json
[
  {
    "id": 1,
    "name": "Grand Hotel",
    "address": "123 Main Street, City Center"
  }
]
```

#### Получить свободные номера
```http
GET /api/hotels/rooms?startDate=2025-11-01&endDate=2025-11-05
Authorization: Bearer <token>
```

#### Получить рекомендованные номера (с учетом равномерной загрузки)
```http
GET /api/hotels/rooms/recommend?startDate=2025-11-01&endDate=2025-11-05
Authorization: Bearer <token>
```

**Ответ**:
```json
[
  {
    "id": 1,
    "hotelId": 1,
    "hotelName": "Grand Hotel",
    "number": "101",
    "available": true,
    "timesBooked": 0
  }
]
```

### Администрирование отелей (ADMIN)

#### Создать отель
```http
POST /api/hotels/hotels
Authorization: Bearer <admin-token>
Content-Type: application/json

{
  "name": "Luxury Resort",
  "address": "456 Beach Road"
}
```

#### Создать номер
```http
POST /api/hotels/rooms
Authorization: Bearer <admin-token>
Content-Type: application/json

{
  "hotelId": 1,
  "number": "501",
  "available": true
}
```

### Администрирование пользователей (ADMIN)

#### Создать пользователя
```http
POST /api/bookings/user
Authorization: Bearer <admin-token>
Content-Type: application/json

{
  "username": "newadmin",
  "password": "securepassword",
  "role": "ADMIN"
}
```

#### Обновить пользователя
```http
PATCH /api/bookings/user
Authorization: Bearer <admin-token>
Content-Type: application/json

{
  "userId": 3,
  "username": "updateduser",
  "password": "newpassword",
  "role": "USER"
}
```

#### Удалить пользователя
```http
DELETE /api/bookings/user?userId=3
Authorization: Bearer <admin-token>
```

## Примеры использования

### Сценарий 1: Регистрация и создание бронирования

```bash
# 1. Регистрация
curl -X POST http://localhost:8080/api/bookings/user/register \
  -H "Content-Type: application/json" \
  -d '{"username": "testuser", "password": "test123"}'

# Ответ: {"token": "eyJ...", "username": "testuser", "role": "USER"}

# 2. Создание бронирования с автоподбором номера
curl -X POST http://localhost:8080/api/bookings/booking \
  -H "Authorization: Bearer eyJ..." \
  -H "Content-Type: application/json" \
  -d '{
    "startDate": "2025-11-01",
    "endDate": "2025-11-05",
    "autoSelect": true
  }'

# 3. Просмотр своих бронирований
curl -X GET http://localhost:8080/api/bookings/bookings \
  -H "Authorization: Bearer eyJ..."
```

### Сценарий 2: Администратор создает отель и номера

```bash
# 1. Вход как администратор
curl -X POST http://localhost:8080/api/bookings/user/auth \
  -H "Content-Type: application/json" \
  -d '{"username": "admin", "password": "admin"}'

# Ответ: {"token": "eyJ...", "username": "admin", "role": "ADMIN"}

# 2. Создание отеля
curl -X POST http://localhost:8080/api/hotels/hotels \
  -H "Authorization: Bearer eyJ..." \
  -H "Content-Type: application/json" \
  -d '{"name": "New Hotel", "address": "789 New Street"}'

# 3. Создание номера
curl -X POST http://localhost:8080/api/hotels/rooms \
  -H "Authorization: Bearer eyJ..." \
  -H "Content-Type: application/json" \
  -d '{"hotelId": 4, "number": "101", "available": true}'
```

### Сценарий 3: Проверка алгоритма равномерной загрузки

```bash
# 1. Получить рекомендованные номера
curl -X GET "http://localhost:8080/api/hotels/rooms/recommend?startDate=2025-11-01&endDate=2025-11-05" \
  -H "Authorization: Bearer eyJ..."

# Ответ покажет номера, отсортированные по timesBooked (от меньшего к большему)

# 2. Создать бронирование для наименее загруженного номера
curl -X POST http://localhost:8080/api/bookings/booking \
  -H "Authorization: Bearer eyJ..." \
  -H "Content-Type: application/json" \
  -d '{
    "startDate": "2025-11-01",
    "endDate": "2025-11-05",
    "autoSelect": true
  }'

# 3. Снова запросить рекомендации — порядок номеров изменится
curl -X GET "http://localhost:8080/api/hotels/rooms/recommend?startDate=2025-12-01&endDate=2025-12-05" \
  -H "Authorization: Bearer eyJ..."
```

## Тестирование

### Запуск тестов

Тесты запускаются в процессе сборки Docker-образов. Для ручного запуска:

```bash
# Тесты Hotel Service
cd hotel-service
docker run --rm -v $(pwd):/app -w /app maven:3.9-eclipse-temurin-17 mvn test

# Тесты Booking Service
cd booking-service
docker run --rm -v $(pwd):/app -w /app maven:3.9-eclipse-temurin-17 mvn test
```

### Тестовые сценарии

Система включает следующие тестовые сценарии:

1. **Контекстные тесты**: проверка загрузки Spring контекста для всех сервисов
2. **Интеграционные тесты**: проверка взаимодействия между сервисами
3. **Негативные тесты**: проверка обработки ошибок и граничных случаев

## Логирование и мониторинг

### Структура логов

Все сервисы используют структурированное логирование с трассировкой запросов.

**Пример лога**:
```
2025-10-25 12:00:00.123 DEBUG [booking-service,abc123] Creating booking for user: testuser
2025-10-25 12:00:00.456 INFO  [booking-service,abc123] Booking created with ID: 1 in PENDING status
2025-10-25 12:00:00.789 INFO  [booking-service,abc123] Confirming room availability for booking: 1
2025-10-25 12:00:01.234 INFO  [booking-service,abc123] Room availability confirmed for booking: 1
2025-10-25 12:00:01.567 INFO  [booking-service,abc123] Booking confirmed: 1
```

### Корреляция запросов

Каждое бронирование имеет уникальный `bookingId`, который используется для трассировки всех связанных операций:
- Создание бронирования в Booking Service
- Запрос на подтверждение доступности в Hotel Service
- Обновление статуса бронирования
- Компенсация при сбое

### Мониторинг через Eureka Dashboard

Eureka Dashboard (http://localhost:8761) показывает:
- Статус всех зарегистрированных сервисов
- Количество экземпляров каждого сервиса
- Время последнего heartbeat
- Общее здоровье системы

## Предзаполненные данные

При запуске системы автоматически создаются:

### Пользователи

1. **Администратор**:
   - ID: 1
   - Username: `admin`
   - Password: `admin`
   - Role: `ADMIN`

2. **Пользователь**:
   - ID: 2
   - Username: `user`
   - Password: `user`
   - Role: `USER`

### Отели

1. **Grand Hotel**: 123 Main Street, City Center
2. **Beach Resort**: 456 Ocean Drive, Beachfront
3. **Mountain Lodge**: 789 Alpine Road, Mountains

### Номера

- **Grand Hotel**: 101, 102, 103
- **Beach Resort**: 201, 202
- **Mountain Lodge**: 301, 302, 303

Все номера доступны (`available = true`) и имеют начальное значение `times_booked = 0`.

## Troubleshooting

### Проблема: Сервисы не стартуют

**Решение**:
1. Проверьте, что порты 8080, 8081, 8082, 8761 не заняты
2. Проверьте логи: `docker-compose logs`
3. Перезапустите сервисы: `docker-compose down && docker-compose up --build`

### Проблема: "Service unavailable" ошибки

**Причина**: Сервисы еще не зарегистрировались в Eureka или не готовы обрабатывать запросы.

**Решение**:
1. Подождите 30-60 секунд после запуска
2. Проверьте Eureka Dashboard: http://localhost:8761
3. Убедитесь, что все сервисы показывают статус "UP"

### Проблема: JWT токен невалидный

**Причина**: Токен истек (срок действия 1 час) или был сгенерирован с другим секретным ключом.

**Решение**:
1. Повторите аутентификацию для получения нового токена
2. Убедитесь, что во всех сервисах одинаковый `jwt.secret`

### Проблема: Бронирование не создается

**Причина**: Возможны конфликты дат или отсутствие свободных номеров.

**Решение**:
1. Проверьте доступность номеров: `GET /api/hotels/rooms?startDate=...&endDate=...`
2. Проверьте формат дат (должен быть ISO: `YYYY-MM-DD`)
3. Убедитесь, что даты не в прошлом и `startDate < endDate`

## Структура проекта

```
Spring-Boot-Razuvaev/
├── eureka-server/
│   ├── src/
│   │   ├── main/
│   │   │   ├── java/com/hotel/eureka/
│   │   │   │   └── EurekaServerApplication.java
│   │   │   └── resources/
│   │   │       └── application.yml
│   │   └── test/
│   ├── Dockerfile
│   └── pom.xml
│
├── api-gateway/
│   ├── src/
│   │   ├── main/
│   │   │   ├── java/com/hotel/gateway/
│   │   │   │   ├── filter/
│   │   │   │   │   └── JwtAuthenticationFilter.java
│   │   │   │   └── ApiGatewayApplication.java
│   │   │   └── resources/
│   │   │       └── application.yml
│   │   └── test/
│   ├── Dockerfile
│   └── pom.xml
│
├── booking-service/
│   ├── src/
│   │   ├── main/
│   │   │   ├── java/com/hotel/booking/
│   │   │   │   ├── client/
│   │   │   │   │   └── HotelServiceClient.java
│   │   │   │   ├── controller/
│   │   │   │   │   ├── BookingController.java
│   │   │   │   │   └── UserController.java
│   │   │   │   ├── dto/
│   │   │   │   ├── entity/
│   │   │   │   │   ├── Booking.java
│   │   │   │   │   ├── BookingStatus.java
│   │   │   │   │   └── User.java
│   │   │   │   ├── exception/
│   │   │   │   ├── repository/
│   │   │   │   │   ├── BookingRepository.java
│   │   │   │   │   └── UserRepository.java
│   │   │   │   ├── security/
│   │   │   │   │   ├── JwtAuthenticationFilter.java
│   │   │   │   │   ├── JwtTokenProvider.java
│   │   │   │   │   └── SecurityConfig.java
│   │   │   │   ├── service/
│   │   │   │   │   ├── BookingService.java
│   │   │   │   │   └── UserService.java
│   │   │   │   └── BookingServiceApplication.java
│   │   │   └── resources/
│   │   │       ├── application.yml
│   │   │       └── data.sql
│   │   └── test/
│   ├── Dockerfile
│   └── pom.xml
│
├── hotel-service/
│   ├── src/
│   │   ├── main/
│   │   │   ├── java/com/hotel/hotelservice/
│   │   │   │   ├── controller/
│   │   │   │   │   ├── HotelController.java
│   │   │   │   │   └── RoomController.java
│   │   │   │   ├── dto/
│   │   │   │   ├── entity/
│   │   │   │   │   ├── BookingSlot.java
│   │   │   │   │   ├── Hotel.java
│   │   │   │   │   └── Room.java
│   │   │   │   ├── exception/
│   │   │   │   ├── mapper/
│   │   │   │   │   ├── HotelMapper.java
│   │   │   │   │   └── RoomMapper.java
│   │   │   │   ├── repository/
│   │   │   │   │   ├── BookingSlotRepository.java
│   │   │   │   │   ├── HotelRepository.java
│   │   │   │   │   └── RoomRepository.java
│   │   │   │   ├── security/
│   │   │   │   │   ├── JwtAuthenticationFilter.java
│   │   │   │   │   ├── JwtTokenProvider.java
│   │   │   │   │   └── SecurityConfig.java
│   │   │   │   ├── service/
│   │   │   │   │   ├── HotelService.java
│   │   │   │   │   └── RoomService.java
│   │   │   │   └── HotelServiceApplication.java
│   │   │   └── resources/
│   │   │       ├── application.yml
│   │   │       └── data.sql
│   │   └── test/
│   ├── Dockerfile
│   └── pom.xml
│
├── docker-compose.yml
├── .gitignore
└── README.md
```

### Структура

- Зависимости через интерфейсы
- Четкое разделение слоев: Controller → Service → Repository
- Отсутствие дублирования кода
- Короткие методы с осмысленными именами
- Структура пакетов соответствует архитектуре

## Возможные улучшения

1. **Централизованная конфигурация**: Spring Cloud Config для управления конфигурацией
2. **Распределенная трассировка**: Spring Cloud Sleuth + Zipkin для детальной трассировки
3. **API Documentation**: полная документация через Swagger UI для всех эндпойнтов
4. **Кэширование**: Redis для кэширования часто запрашиваемых данных
5. **Мониторинг**: Prometheus + Grafana для метрик и алертов
6. **Message Queue**: RabbitMQ или Kafka для асинхронного взаимодействия
7. **База данных**: переход на PostgreSQL для production-среды
8. **Аудит**: логирование всех изменений данных
9. **Rate Limiting**: ограничение частоты запросов
10. **API Versioning**: версионирование API для обратной совместимости

## Лицензия

MIT License

Copyright (c) 2025 Разуваев Денис

Данный проект создан в образовательных целях.
