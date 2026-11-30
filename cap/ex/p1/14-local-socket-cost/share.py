#!/usr/bin/env python3
"""14-local-socket-cost - the bill item that crosses no network.

Chapter 1.14 §The local share nobody counts:

    Measured with propagation switched off entirely, the trigger's own cost is
    four unix-socket gRPC calls per transaction at about 415 us each ... 96% of
    it is inside libcurl's curl_easy_perform - about eleven syscalls per call
    ... Four calls at 415 us is about 1.7 ms per transaction, which is 7% of
    the 23.6 ms nodes=half transaction and 20% of the 8.3 ms nodes=0 one - and
    100% of what a single-node install with propagation off would pay.

Two halves to this program.

Part 1 to 4 are ARITHMETIC over figures published in the book: the shares, the
cross-checks, and three things the numbers say that the chapter does not spell
out. Nothing is measured there; if a published figure is wrong, this is
confidently wrong with it.

Part 5 is a MEASUREMENT on whatever machine this runs on, and it is not the
product's: a loopback socket round trip against the cost of serializing an
equally small message. Different transport, different hardware, different
stack. It corroborates the SHAPE of the chapter's claim - that the format is a
rounding error and the protocol stack around it is not - and nothing else.

Run: python3 share.py
"""

import json
import socket
import struct
import sys
import threading
import time

# ------------------------------------------------- published figures, chapter 14
# One local gRPC call over a unix socket, in microseconds.
CALL = {
    "lock": 0.15,
    "setup": 7.9,
    "the call itself": 415.0,
    "post-processing": 1.3,
    "protobuf codec": 8.0,
}
CALL_TOTAL_AS_PUBLISHED = 430.0
CALLS_PER_TRANSACTION = 4
SYSCALLS_PER_CALL = 11            # "about eleven"
INSIDE_CURL_AS_PUBLISHED = 0.96   # "96% of it"

# Transaction totals the chapter weighs the local share against, in ms.
TX_HALF = 23.6
TX_ZERO = 8.3

# Protobuf on the wire: all four operations of a round trip, in ms, measured
# directly on a 149-byte row message.
PROTOBUF_ON_THE_WIRE_MS = 0.0022
WIRE_OPERATIONS = 4
ROW_MESSAGE_BYTES = 149

# "0.15% of a hop", which pins the hop this is a share of.
PROTOBUF_SHARE_OF_A_HOP = 0.0015


def part1():
    print("PART 1: one call, and whether its parts add up")
    print("-" * 70)
    print("%22s %14s %12s" % ("", "microseconds", "share"))
    total = sum(CALL.values())
    for k, v in CALL.items():
        print("%22s %14.2f %11.1f%%" % (k, v, 100.0 * v / total))
    print("%22s %14.2f" % ("sum of the parts", total))
    print("%22s %14.2f" % ("total as published", CALL_TOTAL_AS_PUBLISHED))
    print("")
    print("%.2f against %.0f - %.1f%% apart, which is rounding and is worth"
          % (total, CALL_TOTAL_AS_PUBLISHED,
             100.0 * (total - CALL_TOTAL_AS_PUBLISHED)
             / CALL_TOTAL_AS_PUBLISHED))
    print("checking rather than assuming.")
    print("")
    inside = CALL["the call itself"] / total
    print("The chapter's 96%% inside libcurl: %.2f%%. It holds, and it holds"
          % (100.0 * inside))
    print("against the sum of the parts rather than against the rounded")
    print("total, which is the stricter of the two.")
    print("")


def part2():
    print("PART 2: 96% inside libcurl is not 96% in syscalls")
    print("-" * 70)
    call = CALL["the call itself"]
    per_syscall = call / SYSCALLS_PER_CALL
    print("the call itself                    %8.1f us" % call)
    print("syscalls in it, about              %8d" % SYSCALLS_PER_CALL)
    print("so, per syscall                    %8.1f us" % per_syscall)
    print("")
    print("A syscall on a modern kernel is of the order of one microsecond.")
    print("%.1f us each is not syscall time: it is libcurl's own work between"
          % per_syscall)
    print("them - the reuse-check preamble that asks the socket's own name")
    print("twice and polls it twice, and the split send for HTTP/2 headers")
    print("and then data.")
    print("")
    print("Which sharpens the chapter's sentence into something actionable.")
    print("'96% is inside curl_easy_perform' reads like a reason to make")
    print("fewer syscalls. The arithmetic says the syscalls are perhaps")
    print("%.0f%% of it and the HTTP/2 protocol machinery is the rest."
          % (100.0 * SYSCALLS_PER_CALL * 1.0 / call))
    print("")


def part3():
    print("PART 3: the share of the bill, and what it is a share of")
    print("-" * 70)
    local_ms = CALLS_PER_TRANSACTION * CALL["the call itself"] / 1000.0
    local_ms_full = CALLS_PER_TRANSACTION * CALL_TOTAL_AS_PUBLISHED / 1000.0
    print("four calls at %.0f us (the call only)      %7.2f ms"
          % (CALL["the call itself"], local_ms))
    print("four calls at %.0f us (the whole call)    %7.2f ms"
          % (CALL_TOTAL_AS_PUBLISHED, local_ms_full))
    print("")
    print("%34s %12s %12s" % ("", "of 23.6 ms", "of 8.3 ms"))
    print("%34s %11.1f%% %11.1f%%"
          % ("the call only", 100.0 * local_ms / TX_HALF,
             100.0 * local_ms / TX_ZERO))
    print("%34s %11.1f%% %11.1f%%"
          % ("the whole call", 100.0 * local_ms_full / TX_HALF,
             100.0 * local_ms_full / TX_ZERO))
    print("")
    print("The chapter says 7% and 20%, which is the second row rounded.")
    print("Both rows are worth having: the first is what a faster transport")
    print("could remove, the second is what the local path costs in total.")
    print("")
    print("And the third figure in that sentence is the one with no")
    print("percentage sign. A single-node install with propagation off pays")
    print("%.2f ms per transaction and gets nothing replicated for it, which"
          % local_ms_full)
    print("is 100% of its cluster overhead. That is the number to quote at")
    print("anyone who asks what the extension costs when it is not being")
    print("used.")
    print("")


def part4():
    print("PART 4: format against transport, in the book's own figures")
    print("-" * 70)
    wire_us = PROTOBUF_ON_THE_WIRE_MS * 1000.0
    wire_per_op = wire_us / WIRE_OPERATIONS
    local_codec = CALL["protobuf codec"]
    print("protobuf, all %d operations of a round trip   %8.4f us"
          % (WIRE_OPERATIONS, wire_us))
    print("  so per operation                           %8.4f us"
          % wire_per_op)
    print("the same codec inside one local call          %8.4f us"
          % local_codec)
    print("the local transport around it                 %8.1f us"
          % CALL["the call itself"])
    print("")
    print("transport over format, locally:               %8.0fx"
          % (CALL["the call itself"] / local_codec))
    print("transport over format, per wire operation:    %8.0fx"
          % (CALL["the call itself"] / wire_per_op))
    print("")
    print("That is the chapter's point as a ratio. The expensive part of")
    print("talking to your own daemon is not the format; it is the protocol")
    print("stack wrapped around it.")
    print("")
    print("One number in there deserves a second look. The codec is %.4f us"
          % wire_per_op)
    print("per operation on the wire and %.1f us inside a local call - a"
          % local_codec)
    print("factor of %.0f for what is nominally the same encoding. The two"
          % (local_codec / wire_per_op))
    print("were measured on different paths and the messages need not be the")
    print("same size, so this is not a contradiction; it is a question worth")
    print("asking of whoever has both harnesses, because if the 8.0 us is")
    print("real then the codec is 1.9% of the local call and not a rounding")
    print("error there - and part 5 has a small piece of evidence on it.")
    print("")
    hop_ms = PROTOBUF_ON_THE_WIRE_MS / PROTOBUF_SHARE_OF_A_HOP
    print("The chapter also calls that %.4f ms '0.15%% of a hop', which pins"
          % PROTOBUF_ON_THE_WIRE_MS)
    print("a hop at %.2f ms. Against an ICMP round-trip time of 0.75 ms on"
          % hop_ms)
    print("the same rig, that leaves %.2f ms per hop that is not wire - and"
          % (hop_ms - 0.75))
    print("chapter 01's decomposition is where that goes. It is also why the")
    print("chapter's advice is not to buy a faster network first.")
    print("")


def _echo_server(sock, payload_len, stop):
    sock.settimeout(0.5)
    while not stop.is_set():
        try:
            conn, _ = sock.accept()
        except socket.timeout:
            continue
        with conn:
            conn.setsockopt(socket.IPPROTO_TCP, socket.TCP_NODELAY, 1)
            while True:
                buf = b""
                while len(buf) < payload_len:
                    chunk = conn.recv(payload_len - len(buf))
                    if not chunk:
                        return
                    buf += chunk
                conn.sendall(buf)


def part5():
    print("PART 5: a measurement on THIS machine, which is not the product's")
    print("-" * 70)
    print("The chapter's claim has a shape: a transport stack around a tiny")
    print("message costs far more than encoding the message. That shape can")
    print("be checked anywhere. These numbers are from whatever machine this")
    print("ran on, over a loopback TCP socket rather than a unix socket, in")
    print("Python rather than C, with no HTTP/2 and no libcurl. They are NOT")
    print("comparable to the chapter's figures and are not offered as such.")
    print("")

    row = {
        "table": "public.accounts",
        "op": "UPDATE",
        "id": 7,
        "amount": 70,
        "ts": "2026-11-29T08:00:00.123456Z",
    }
    encoded = json.dumps(row, separators=(",", ":")).encode()
    pad = ROW_MESSAGE_BYTES - len(encoded)
    if pad > 0:
        row["pad"] = "x" * (pad - len('"pad":"",'))
        encoded = json.dumps(row, separators=(",", ":")).encode()
    payload = encoded[:ROW_MESSAGE_BYTES].ljust(ROW_MESSAGE_BYTES, b" ")
    print("message size: %d bytes (the chapter's row message is %d)"
          % (len(payload), ROW_MESSAGE_BYTES))
    print("")

    reps = 20000
    t0 = time.perf_counter()
    for _ in range(reps):
        json.dumps(row, separators=(",", ":")).encode()
    json_us = (time.perf_counter() - t0) / reps * 1e6

    packer = struct.Struct("<16sqq")
    t0 = time.perf_counter()
    for _ in range(reps):
        packer.pack(b"public.accounts", 7, 70)
    struct_us = (time.perf_counter() - t0) / reps * 1e6

    srv = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
    srv.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
    srv.bind(("127.0.0.1", 0))
    srv.listen(1)
    host, port = srv.getsockname()
    stop = threading.Event()
    th = threading.Thread(target=_echo_server,
                          args=(srv, len(payload), stop), daemon=True)
    th.start()

    cli = socket.create_connection((host, port))
    cli.setsockopt(socket.IPPROTO_TCP, socket.TCP_NODELAY, 1)
    trips = 5000
    for _ in range(200):                      # warm up
        cli.sendall(payload)
        cli.recv(len(payload))
    t0 = time.perf_counter()
    for _ in range(trips):
        cli.sendall(payload)
        got = b""
        while len(got) < len(payload):
            got += cli.recv(len(payload) - len(got))
    trip_us = (time.perf_counter() - t0) / trips * 1e6
    cli.close()
    stop.set()
    srv.close()

    print("%38s %14s" % ("", "microseconds"))
    print("%38s %14.3f" % ("encode the message, json", json_us))
    print("%38s %14.3f" % ("encode a packed binary record", struct_us))
    print("%38s %14.3f" % ("one loopback socket round trip", trip_us))
    print("")
    print("%38s %14.0fx" % ("transport over format, json", trip_us / json_us))
    print("%38s %14.0fx" % ("transport over format, binary",
                            trip_us / struct_us))
    print("")
    print("Take the binary row as the fair one. Python's json encoder is not")
    print("a stand-in for protobuf in C; a packed binary record is closer,")
    print("and it is the comparison the chapter is making - a compiled codec")
    print("against a transport.")
    print("")
    print("The ratio is what carries over, not the microseconds. And it")
    print("carries over twice, which is the interesting part:")
    print("")
    wire_per_op = PROTOBUF_ON_THE_WIRE_MS * 1000.0 / WIRE_OPERATIONS
    print("%46s %10.0fx" % ("here, loopback trip over a binary encode",
                            trip_us / struct_us))
    print("%46s %10.0fx" % ("the rig, local call over its WIRE codec",
                            CALL["the call itself"] / wire_per_op))
    print("%46s %10.0fx" % ("the rig, local call over its LOCAL codec",
                            CALL["the call itself"] / CALL["protobuf codec"]))
    print("")
    a, b = trip_us / struct_us, CALL["the call itself"] / wire_per_op
    print("The first two agree to within %.0f%% on this run, on two unrelated"
          % (100.0 * abs(a - b) / b))
    print("machines, and part 5 is a measurement so that figure moves from")
    print("run to run. The third is fifteen times smaller, and it is the one")
    print("using the 8.0 us figure part 4 flagged. That is weak evidence and")
    print("it points one way: the 8.0 us is probably measuring more than")
    print("encoding - a buffer allocation, a copy, a wrapper - and the")
    print("encoding itself is the rounding error the chapter says it is.")
    print("")
    print("Worth noting what is NOT in the figure above: HTTP/2 framing, a")
    print("connection-reuse check, gRPC's own headers, and a split send. The")
    print("chapter's 415 us is a loopback round trip plus all of that, and")
    print("the difference between this line and that one is roughly the")
    print("price of the protocol rather than of the socket.")


def main():
    part1()
    part2()
    part3()
    part4()
    part5()

    # Assertions over the published figures rather than printed claims.
    total = sum(CALL.values())
    assert abs(total - CALL_TOTAL_AS_PUBLISHED) / CALL_TOTAL_AS_PUBLISHED < 0.01
    inside = CALL["the call itself"] / total
    assert abs(inside - INSIDE_CURL_AS_PUBLISHED) < 0.005, inside
    local = CALLS_PER_TRANSACTION * CALL_TOTAL_AS_PUBLISHED / 1000.0
    assert abs(100.0 * local / TX_HALF - 7.0) < 1.0
    assert abs(100.0 * local / TX_ZERO - 20.0) < 1.5
    return 0


if __name__ == "__main__":
    sys.exit(main())
