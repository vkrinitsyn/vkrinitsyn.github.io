# Часть 4. Микросервисы и дальше

*[страница части и её аннотация](p4/00-part.md) &middot; [указатель книги](book.md) &middot; [English](../part4.md)*

## Содержание

| | Глава | Текст | Примеры | Рисунки | Источники | EN |
|---|---|---|---|---|---|---|
| 4.01 | [Клей переехал в базу данных](p4/01-the-glue-moved-into-the-database.md) | набросок | - | - | да | да |
| 4.02 | [Серверные функции: Python рядом с данными](p4/02-server-functions-python-next-to-the-data.md) | набросок | - | - | да | да |
| 4.03 | [Привязки: `DB`, `CH`, `SECRET`, DataFusion](p4/03-the-bindings-db-ch-secret-datafusion.md) | набросок | - | - | да | да |
| 4.04 | [Тестирование функции и `test(level)`](p4/04-testing-a-function-and-test-level.md) | набросок | - | - | да | да |
| 4.05 | [Каденция, предохранитель, формирователь трафика](p4/05-cadence-circuit-breaker-traffic-shaper.md) | набросок | - | - | да | да |
| 4.06 | [etcd API v3 как хранилище ключ-значение кластера](p4/06-etcd-api-v3-as-the-clusters-key-value-store.md) | набросок | - | - | да | да |
| 4.07 | [Очереди с порядком и гарантией доставки](p4/07-queues-with-order-and-delivery-guarantee.md) | набросок | - | - | да | да |
| 4.08 | [Ключ, очередь, Python - и ни одного SQL по дороге](p4/08-key-to-queue-to-python-with-no-sql-on-the-way.md) | набросок | - | - | да | да |
| 4.09 | [Уведомление или сохранённое сообщение?](p4/09-notification-or-stored-message.md) | набросок | - | - | да | да |
| 4.10 | [Мост: AMQP 1.0/JMS, MQTT 5, Kafka, HTTP, CloudEvents](p4/10-the-bridge-amqp-1-0-jms-mqtt-5-kafka-http-cloudevents.md) | набросок | - | - | да | да |
| 4.11 | [ClickHouse: очереди и теневой кластер](p4/11-clickhouse-queues-and-the-shadow-cluster.md) | набросок | - | - | да | да |
| 4.12 | [MPP: DataFusion против объявленной топологии](p4/12-mpp-datafusion-against-a-declared-topology.md) | набросок | - | - | да | да |
| 4.13 | [Встроенная конфигурация: SQLite и Turso](p4/13-embedded-configuration-sqlite-and-turso.md) | набросок | - | - | да | да |
| 4.14 | [Lite-узел как листовая зона доступности](p4/14-the-lite-node-as-a-leaf-az.md) | набросок | - | - | да | да |
| 4.15 | [Гибридные кластеры: PostgreSQL, MySQL, SQLite](p4/15-hybrid-clusters-postgresql-mysql-sqlite.md) | набросок | - | - | да | да |
| 4.16 | [Коммутирующие патчи: изменение строки, которое никого не блокирует](p4/16-commuting-patches-the-row-change-that-blocks-nobody.md) | набросок | - | - | да | да |
| 4.17 | [Документы: API MongoDB, `jsonb` и коммутирующие патчи](p4/17-documents-mongodb-api-jsonb-and-commuting-patches.md) | набросок | - | - | да | да |
| 4.18 | [Размещение данных: PostgreSQL, ClickHouse, Mongo, S3](p4/18-data-placement-postgresql-clickhouse-mongo-s3.md) | набросок | - | - | да | да |
| 4.19 | [Обнаружение сервисов: DNS](p4/19-service-discovery-dns.md) | набросок | - | - | да | да |
| 4.20 | [LLM как клей](p4/20-llm-as-glue.md) | набросок | - | - | да | да |
| 4.21 | [Измеренное качество модели и ограждение](p4/21-measured-model-quality-and-the-guardrail.md) | набросок | - | - | да | да |

*Примеры: написано / проверено / всего. Проверено - запускалось на том, о чём пример: проверка в CI или запуск на реальном кластере. Пример, написанный для стенда, которого ни у кого нет, написан, но не проверен. Рисунки: нарисовано / всего.*

