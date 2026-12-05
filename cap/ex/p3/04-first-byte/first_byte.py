# Simulated, for chapter 3.04: why one byte is enough for one port to carry
# both protocols. It opens no socket, touches no node and reads no file: the
# TLS 1.3 ClientHello is produced in memory by Python's ssl module through a
# pair of memory buffers, and the plaintext openings are constants.
#
# What it models, in the chapter's words: the listener reads the first byte of
# a connection and tells a TLS handshake from plaintext. It does not model the
# product's listener, and says nothing of what the product does next.
import ssl


def first_byte_says(data: bytes) -> str:
    # A TLS record of type 22 (0x16) is a handshake; nothing a plaintext
    # gRPC or HTTP peer sends first begins with that byte.
    return "TLS handshake" if data[:1] == b"\x16" else "plaintext"


# A client's first flight of TLS 1.3, made in memory.
ctx = ssl.SSLContext(ssl.PROTOCOL_TLS_CLIENT)
ctx.minimum_version = ssl.TLSVersion.TLSv1_3
ctx.check_hostname = False
ctx.verify_mode = ssl.CERT_NONE
incoming, outgoing = ssl.MemoryBIO(), ssl.MemoryBIO()
tls = ctx.wrap_bio(incoming, outgoing)
try:
    tls.do_handshake()
except ssl.SSLWantReadError:
    pass  # it has written its hello and waits for the server's
hello = outgoing.read()

openings = [
    ("TLS 1.3 ClientHello", hello),
    ("plaintext gRPC (HTTP/2 preface)", b"PRI * HTTP/2.0\r\n\r\nSM\r\n\r\n"),
    ("plaintext HTTP/1.1 request", b"GET / HTTP/1.1\r\n"),
]

print(f"python ssl: {ssl.OPENSSL_VERSION}")
print(f"ClientHello: {len(hello)} bytes; record type {hello[0]:#04x}, "
      f"handshake type {hello[5]:#04x} (1 = ClientHello)")
print()
print(f"{'connection opens with':34} {'first byte':12} the listener reads")
for name, data in openings:
    b = data[0]
    shown = f"{b:#04x}" + (f" '{chr(b)}'" if 32 <= b < 127 else "")
    print(f"{name:34} {shown:12} {first_byte_says(data)}")
