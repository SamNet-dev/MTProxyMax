#!/usr/bin/env python3
"""A small FakeTLS client for tests. Python standard library only.

Usage: faketls_client.py <host> <port> <ee-secret>

Sends the ClientHello of an MTProto FakeTLS client and checks that the answer is signed
with the key of the secret. Only an engine that knows the key can sign it; the masking
site behind the proxy cannot. Exit code: 0 signed, 1 not signed or closed, 2 bad usage.
"""
import hashlib
import hmac
import os
import socket
import struct
import sys
import time


def extension(kind, body):
    return struct.pack(">HH", kind, len(body)) + body


def client_hello(domain):
    name = domain.encode()
    extensions = b"".join([
        extension(0, struct.pack(">HBH", len(name) + 3, 0, len(name)) + name),
        extension(23, b""),
        extension(0xFF01, b"\0"),
        extension(10, bytes.fromhex("0008001d001700180019")),
        extension(11, b"\1\0"),
        extension(16, bytes.fromhex("000c02683208687474702f312e31")),
        extension(13, bytes.fromhex("001004030804040105030805050108060601")),
        extension(51, struct.pack(">HHH", 36, 29, 32) + os.urandom(32)),
        extension(45, b"\1\1"),
        extension(43, bytes.fromhex("0403040303")),
    ])
    start = b"\3\3" + b"\0" * 32 + b"\x20" + os.urandom(32)
    start += bytes.fromhex("0020130113021303c02bc02fc02cc030cca9cca8c013c014009c009d002f0035000a") + b"\1\0"
    # Clients pad the whole record to 517 bytes
    padding = 517 - 5 - 4 - len(start) - 2 - len(extensions) - 4
    if padding > 0:
        extensions += extension(21, b"\0" * padding)
    body = start + struct.pack(">H", len(extensions)) + extensions
    message = b"\1" + struct.pack(">I", len(body))[1:] + body
    return b"\x16\3\1" + struct.pack(">H", len(message)) + message


def sign(key, hello):
    """The random field (bytes 11..43) carries the HMAC of the hello, mixed with the time."""
    digest = bytearray(hmac.new(key, hello, hashlib.sha256).digest())
    for i, byte in enumerate(struct.pack("<I", int(time.time()))):
        digest[28 + i] ^= byte
    return hello[:11] + bytes(digest) + hello[43:]


def read_exactly(connection, size):
    data = b""
    while len(data) < size:
        part = connection.recv(size - len(data))
        if not part:
            raise EOFError("connection closed")
        data += part
    return data


def read_record(connection):
    header = read_exactly(connection, 5)
    return header + read_exactly(connection, struct.unpack(">H", header[3:])[0])


def handshake(host, port, secret):
    key, domain = bytes.fromhex(secret[2:34]), bytes.fromhex(secret[34:]).decode()
    with socket.create_connection((host, port), 10) as connection:
        connection.settimeout(10)
        hello = sign(key, client_hello(domain))
        connection.sendall(hello)
        answer = read_record(connection)
        if answer[0] != 0x16:
            return False
        # ServerHello, ChangeCipherSpec and one or more data records are signed together
        for _ in range(8):
            answer += read_record(connection)
            unsigned = answer[:11] + b"\0" * 32 + answer[43:]
            expected = hmac.new(key, hello[11:43] + unsigned, hashlib.sha256).digest()
            if hmac.compare_digest(expected, answer[11:43]):
                return True
    return False


def main():
    if len(sys.argv) != 4 or not sys.argv[3].startswith("ee") or len(sys.argv[3]) < 36:
        print(__doc__, file=sys.stderr)
        return 2
    try:
        signed = handshake(sys.argv[1], int(sys.argv[2]), sys.argv[3])
    except (OSError, EOFError) as error:
        print("no signed answer:", error)
        return 1
    print("signed answer" if signed else "no signed answer")
    return 0 if signed else 1


if __name__ == "__main__":
    sys.exit(main())
