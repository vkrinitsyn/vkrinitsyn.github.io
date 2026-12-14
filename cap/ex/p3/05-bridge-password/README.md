# 05-bridge-password - a broker login named by a secret, and kept out of every row and log

**Class: Illustrative** - not run for the book, so no output is shown. The
assertions described below are cases B1 to B8 of
`yt-cluster-lite/tests/topology/36b_skv_bridge.sh`, a public script (PolyForm
Noncommercial), read from its text. Its header says it is run by hand, on the
build of `ytserv` that carries the message bridge; no group of
`topology/run_a.sh` names it, and the suite's index does not list it. No run
of it was read for this book.
**Requires:** to read: nothing. To run: the `yt-cluster-lite/tests` repository, a
Docker host with the topology fixture up on the build that carries the
bridge and the secret store, and the Eclipse Mosquitto image the script
starts as the broker. Every node of the fixture runs with the app key.

**Chapter:** 3.05, *SecretKV on the etcd KV*
**Supports:** the section *A secret named is not a secret set: the bridge's
password* - that the bridge's broker login is a store secret named by a
setting and opened in `ytserv` when the bridge is built; that the password
reaches no configuration row and no log; that a put of the secret builds the
bridge again; and that a bridge prefix under `/secret/` is refused.

## What it shows

The script starts an MQTT broker that requires a login, and gives one node a
bridge from an etcd queue to it. The bridge's settings name the broker by a
URL with a user and no password, and name the store secret that holds the
password.

| case | what the script does | what it asserts | status |
|---|---|---|---|
| B1 | turns the store on, makes the master key, approves every node; puts the broker's password, and a wrong one, as two secrets | every node holds version 1; both are sealed | **tested**, not in the nightly |
| B2 | starts the broker | it runs and refuses an anonymous client | **tested**, not in the nightly |
| B3 | writes one node's bridge settings | the bridge runs there, the node's view showing the broker's URL with the password masked, and on no other node | **tested**, not in the nightly |
| B4 | puts a message on the queue | it reaches the broker's subscriber: the login, made with the secret's value, worked | **tested**, not in the nightly |
| B6 | names the wrong secret instead, puts a message, then names the right one again | the bridge is built again; the broker refuses the login; the message does not go through meanwhile, and arrives once the right secret is named: held, not lost | **tested**, not in the nightly |
| B8 | changes the broker's password and puts the new value under the same secret, changing no setting | the bridge sees its secret change, is built again, and a message goes through with the new password | **tested**, not in the nightly |
| B5 | searches every node's configuration table and every node's log for all three passwords, plain and URL-encoded | none is found in either | **tested**, not in the nightly |
| B7 | sets a bridge prefix under `/secret/` | the node logs the refusal, saying the prefix is one it serves no remote caller, and no bridge of it runs | **tested**, not in the nightly |

The script runs them in the order B1 to B4, B6, B8, B5, B7, so that B5's
search covers every password the earlier cases used.

## How to run it

In a clone of `yt-cluster-lite/tests`, on a Docker host, from `topology/`, with the
fixture up on the build that carries the bridge, as the script's header gives
it:

```sh
../nightly/locked.sh ./run_a.sh 36b_skv_bridge.sh
```

On a build without the bridge the script says so and skips.

## What to look for

- **B3's masked URL.** What the node reports, like what replicates, carries
  the user and the secret's name; the password exists only in `ytserv`'s
  memory when it builds the bridge's configuration.
- **B5 searches for the URL-encoded form too.** The test passwords contain an
  `@`, so a password that slipped into a URL would appear as `%40`; neither
  form is in any row or log.
- **B8 changes no setting.** The rebuild follows the secret, not the setting
  that names it.
- **B7 is refused for the mirror's reason.** The bridge runs inside the node
  with the node's own access, so it could read what a remote caller cannot;
  the check is that the prefix is one the node serves to no remote caller.

## What it cannot show

- **A run.** No log of it was read, so this is the script's text, not its
  result on any build.
- **A password written into a URL setting.** Its refusal, with an alert, is
  **shipped**; no case here writes one.
- **The bridge's rotation behaviour.** During a value's rotation the outgoing
  login takes the new value and the listener accepts the old one until the
  end; that is **shipped**, and the script puts a new value rather than
  rotating one. The use-driven rotation is `ex/p3/05-value-rotation/`.
- **Other brokers.** The bridge also speaks AMQP and Kafka; the script uses
  MQTT only.

## Source

`yt-cluster-lite/tests/topology/36b_skv_bridge.sh`, cases B1 to B8 as its header
lists them and in the order its body runs them; `topology/run_a.sh` for the
parts that do not name it.
