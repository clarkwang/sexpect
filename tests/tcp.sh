#!/bin/bash

source "$SRCDIR/tests/common.sh"

find_free_port()
{
    python3 -c '
import socket
s = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
s.bind(("127.0.0.1", 0))
print(s.getsockname()[1])
s.close()
'
}

# 1. Basic TCP spawn / expect / send / wait on IPv4 loopback
port=$(find_free_port)
assert "[[ -n $port ]]"
sock="tcp://127.0.0.1:$port"

assert_run sexpect -s "$sock" spawn -ttl 15 bash --norc --noprofile -c 'printf "READY\n"; read -r line; printf "ECHO:%s\n" "$line"'
assert_run sexpect -s "$sock" expect -t 5 "READY"
assert_run sexpect -s "$sock" send -cr "hello-tcp"
assert_run sexpect -s "$sock" expect -t 5 "ECHO:hello-tcp"
assert_run sexpect -s "$sock" wait

# 2. Verify SEXPECT_SOCKFILE env var with tcp://
port=$(find_free_port)
export SEXPECT_SOCKFILE="tcp://127.0.0.1:$port"
assert_run sexpect spawn -ttl 15 echo "from-env-tcp"
assert_run sexpect expect -t 5 "from-env-tcp"
assert_run sexpect wait

# 3. Verify wildcard bind (tcp://:PORT) can be reached via 127.0.0.1
port=$(find_free_port)
assert_run sexpect -s "tcp://:$port" spawn -ttl 15 echo "from-wildcard"
assert_run sexpect -s "tcp://127.0.0.1:$port" expect -t 5 "from-wildcard"
assert_run sexpect -s "tcp://127.0.0.1:$port" wait

# 4. Duplicate spawn on same TCP port must fail
port=$(find_free_port)
assert_run sexpect -s "tcp://127.0.0.1:$port" spawn -ttl 15 sleep 10
negass_run sexpect -s "tcp://127.0.0.1:$port" spawn -ttl 5 echo "should-fail"
assert_run sexpect -s "tcp://127.0.0.1:$port" kill -TERM
negass_run sexpect -s "tcp://127.0.0.1:$port" wait

# 5. Invalid TCP addresses must fail
negass_run sexpect -s "tcp://" spawn echo x
negass_run sexpect -s "tcp://127.0.0.1" spawn echo x
negass_run sexpect -s "tcp://127.0.0.1:0" spawn echo x
negass_run sexpect -s "tcp://127.0.0.1:99999" spawn echo x
negass_run sexpect -s "tcp://:12345" expect "x"

# 6. IPv6 loopback (best-effort, skip if unsupported)
if python3 -c '
import socket
s = socket.socket(socket.AF_INET6, socket.SOCK_STREAM)
s.bind(("::1", 0))
s.close()
' 2>/dev/null; then
    port6=$(python3 -c '
import socket
s = socket.socket(socket.AF_INET6, socket.SOCK_STREAM)
s.bind(("::1", 0))
print(s.getsockname()[1])
s.close()
')
    sock6="tcp://[::1]:$port6"
    assert_run sexpect -s "$sock6" spawn -ttl 15 echo "from-ipv6"
    assert_run sexpect -s "$sock6" expect -t 5 "from-ipv6"
    assert_run sexpect -s "$sock6" wait
fi
