-- 01-classification/schema.sql - fifteen tables, five classes.
--
-- Illustrative: written for the book, not lifted from any system. Plain
-- PostgreSQL - nothing here needs the cluster. The class above each table is
-- the decision; the sentence after it is what decided.

\set ON_ERROR_STOP on

-- ---------------------------------------------------------------- ledger
-- Cannot tolerate a lost or invisible committed write. Something decides on
-- these rows, inside a write, and the decision must hold across whoever looks.

create table account (
    id          bigint primary key,
    holder      text   not null,
    balance     bigint not null,
    constraint account_not_negative check (balance >= 0)
);

create table posting (                  -- double entry: two rows, one sum
    id          bigint primary key,
    account_id  bigint      not null references account (id),
    amount      bigint      not null,
    booked_at   timestamptz not null default now(),
    batch       uuid        not null
);

create table order_state (              -- a state machine with money attached
    order_id    bigint primary key,
    state       text        not null check (state in
                   ('new', 'paid', 'picked', 'shipped', 'cancelled')),
    changed_at  timestamptz not null default now()
);

-- --------------------------------------------------------------- session
-- Cannot tolerate a refused write: the user is holding the phone. Seconds of
-- staleness are invisible to them, and nothing in the business decides on a
-- cart except the checkout, which reads the ledger.

create table cart (
    id          uuid primary key,
    customer_id bigint      not null,
    opened_at   timestamptz not null default now()
);

create table cart_item (
    cart_id     uuid   not null references cart (id) on delete cascade,
    product_id  bigint not null,
    qty         int    not null check (qty > 0),
    primary key (cart_id, product_id)
);

create table session_token (
    token       text primary key,
    customer_id bigint      not null,
    expires_at  timestamptz not null
);

create table feature_flag (             -- per user, so it is session, not catalogue
    customer_id bigint not null,
    flag        text   not null,
    enabled     bool   not null,
    primary key (customer_id, flag)
);

-- ------------------------------------------------------------- catalogue
-- Cannot tolerate a stale read at checkout - a price read a second late is a
-- refund, an argument, or a regulator. Written rarely, so the write latency is
-- bought cheaply.

create table product (
    id          bigint primary key,
    sku         text   not null unique,
    name        text   not null,
    active      bool   not null default true
);

create table price (
    product_id  bigint      not null references product (id),
    valid_from  timestamptz not null,
    amount      bigint      not null,
    currency    char(3)     not null,
    primary key (product_id, valid_from)
);

create table tax_rate (
    country     char(2)     not null,
    category    text        not null,
    rate_bp     int         not null,          -- basis points
    valid_from  timestamptz not null,
    primary key (country, category, valid_from)
);

create table country (
    code        char(2) primary key,
    name        text    not null,
    region      text    not null
);

-- ------------------------------------------------------------- telemetry
-- Cannot tolerate back-pressure onto the application. Nothing decides on these
-- rows inside a write, so they trade ordering, exactness and occasionally a row.

create table event (
    id          bigserial primary key,
    at          timestamptz not null default now(),
    kind        text        not null,
    payload     jsonb       not null
);

create table audit (                    -- the row most often misfiled as ledger
    id          bigserial primary key,
    at          timestamptz not null default now(),
    actor       text        not null,
    action      text        not null,
    subject     text        not null
);

-- ------------------------------------------------------- residency-scoped
-- Cannot tolerate a copy on a machine outside its jurisdiction. That is a
-- placement decision before it is a consistency one, which is why these two are
-- configured in a different order from the rest (see classify.sql).

create table patient (
    id          bigint primary key,
    country     char(2) not null references country (code),
    mrn         text    not null,
    unique (country, mrn)
);

create table patient_note (
    id          bigserial primary key,
    patient_id  bigint      not null references patient (id),
    at          timestamptz not null default now(),
    body        text        not null
);
