# ============================================================================
# SOUI QA Automation Hub — Task Runner
# Команды сгруппированы: инфраструктура / ожидание / тесты / очистка.
# `make` или `make help` — список доступных целей.
# ============================================================================

COMPOSE_FILE := docker/docker-compose.yml
COMPOSE      := docker compose -f $(COMPOSE_FILE)
DB_CONTAINER := soui_qa_db
DB_USER      := qa_admin
DB_NAME      := soui_db
API_URL      := http://localhost:8000

.DEFAULT_GOAL := help
.PHONY: help up down down-v restart logs ps status \
        wait-db wait-api install \
        test-api test-sql test clean

# ----------------------------------------------------------------------------
help:  ## Показать список доступных команд
	@echo "SOUI QA Automation Hub — доступные команды:"
	@grep -E '^[a-zA-Z_-]+:.*?## .*$$' $(MAKEFILE_LIST) | awk 'BEGIN {FS = ":.*?## "}; {printf "  \033[36m%-12s\033[0m %s\n", $$1, $$2}'

# ----------------------------------------------------------------------------
# Инфраструктура
# ----------------------------------------------------------------------------
up:  ## Поднять окружение (с пересборкой образов)
	$(COMPOSE) up -d --build

down:  ## Остановить и удалить контейнеры (volume с БД сохраняется)
	$(COMPOSE) down

down-v:  ## Полный сброс: контейнеры + volume с данными БД
	$(COMPOSE) down -v

restart:  ## Перезапустить окружение с пересборкой
	$(COMPOSE) down
	$(COMPOSE) up -d --build

logs:  ## Смотреть логи всех контейнеров
	$(COMPOSE) logs -f

ps:  ## Статус контейнеров (compose ps)
	$(COMPOSE) ps

status:  ## Короткий статус контейнеров проекта
	@docker ps --filter "name=soui_" --format "table {{.Names}}\t{{.Status}}"

# ----------------------------------------------------------------------------
# Ожидание готовности сервисов (используется в `make test`)
# ----------------------------------------------------------------------------
wait-db:  ## Дождаться готовности PostgreSQL
	@echo "Ждём PostgreSQL..."
	@timeout 60 bash -c 'until docker exec $(DB_CONTAINER) pg_isready -U $(DB_USER) -d $(DB_NAME) >/dev/null 2>&1; do sleep 2; done'
	@echo "PostgreSQL готов."

wait-api:  ## Дождаться готовности FastAPI (/docs)
	@echo "Ждём FastAPI..."
	@timeout 60 bash -c 'until curl -s -f $(API_URL)/docs >/dev/null 2>&1; do sleep 2; done'
	@echo "FastAPI готов."

# ----------------------------------------------------------------------------
# Зависимости
# ----------------------------------------------------------------------------
install:  ## Установить npm-зависимости (npm ci, с fallback на npm install)
	npm ci || npm install

# ----------------------------------------------------------------------------
# Тесты
# ----------------------------------------------------------------------------
test-api:  ## Newman: API-автотесты (ставит newman при первом запуске)
	@test -x node_modules/.bin/newman || npm install
	# Очистка тестового кода 'ПМАТ' — иначе POST-тест упадёт на UNIQUE
	@docker exec -i $(DB_CONTAINER) psql -U $(DB_USER) -d $(DB_NAME) -c "DELETE FROM specialty WHERE code_spec = 'ПМАТ';" >/dev/null 2>&1 || true
	npm run test:api

test-sql:  ## SQL-тесты: 01 (негативные, ожидаем ошибки) + 02 (бизнес-логика)
	@echo "── 01_integrity_and_constraints.sql (ошибки CHECK/FK — ожидаемы) ──"
	@docker exec -i $(DB_CONTAINER) psql -U $(DB_USER) -d $(DB_NAME) < sql-tests/01_integrity_and_constraints.sql || true
	@echo "── 02_business_logic_reports.sql ──"
	docker exec -i $(DB_CONTAINER) psql -U $(DB_USER) -d $(DB_NAME) < sql-tests/02_business_logic_reports.sql

test: up wait-db wait-api test-sql test-api  ## Полный прогон: up + wait + SQL + Newman
	@echo "✅ Все тесты завершены."

# ----------------------------------------------------------------------------
# Очистка
# ----------------------------------------------------------------------------
clean: down-v  ## Полная очистка: контейнеры + volume + node_modules
	rm -rf node_modules
	@echo "Окружение и зависимости удалены."
