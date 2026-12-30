# blood-api-demo

A small JSON tasks API in [Blood](https://github.com/anomalyco/blood), built on its first-party `http` and `kv` packages. One `service` definition generates the router and a typed client, and Swagger UI shows the docs.

Tasks are kept on disk and survive restarts. The server listens on `127.0.0.1` only.

## Requirements

- Blood 0.0.26 (`blood --version`)

## Quick start

```bash
blood run
```

Then open the tasks at [http://localhost:8080/app](http://localhost:8080/app), or the docs at [http://localhost:8080/docs](http://localhost:8080/docs), where you can also send requests. Both work offline.

The API is on `http://localhost:8080`. Set `PORT` to use another port:

```bash
PORT=3000 blood run
```

Press Ctrl-C to stop it.

In the Claude desktop app, start and stop the `blood-api-demo` server from the preview; [`.claude/launch.json`](.claude/launch.json) configures it.

### Data

Tasks are kept in the `data` folder, created where you start the server. Set `DATA_DIR` to use another one:

```bash
DATA_DIR=/tmp/tasks blood run
```

Request bodies can be up to 1 MiB. A change is on disk before the server answers. Only one server can use a folder at a time. To start over, stop the server and delete the folder.

## Routes

| Route | Answers | Errors |
| ----- | ------- | ------ |
| `GET /health` | `200` | |
| `GET /` | `302` to `/docs` | |
| `GET /docs` | `200`, Swagger UI | |
| `GET /docs/assets/5.36.0/...` | `200`, the files of Swagger UI | |
| `GET /app` | `200`, the [web page](#web-page) | |
| `GET /openapi.json` | `200`, the OpenAPI document | |
| `GET /tasks` | `200`, the tasks the [query](#listing-tasks) asks for | `400` bad query |
| `GET /tasks/events` | `200`, a stream of [live updates](#live-updates) | `503` if 100 streams are open |
| `GET /tasks/{id}` | `200` | `404` |
| `POST /tasks` | `201` | `422` invalid JSON or a bad [field](#task-fields) |
| `PATCH /tasks/{id}` | `200`; fields left out or null keep their value | `404`, `422` |
| `DELETE /tasks/{id}` | `204` | `404` |

```bash
curl -X POST localhost:8080/tasks -H 'content-type: application/json' -d '{"title":"buy milk","priority":"high","due":"2027-01-15","tags":["home"]}'
```

```bash
curl -X PATCH localhost:8080/tasks/1 -H 'content-type: application/json' -d '{"done":true}'
```

```bash
curl -i 'localhost:8080/tasks?done=false&sort=due&limit=20'
```

Every `/tasks` route except `/tasks/events` also answers `500` if the data folder cannot be read or written; the server logs why. After a failed write it refuses further changes until you restart it.

### Task fields

```json
{"id":1,"title":"buy milk","done":false,"priority":"high","due":"2027-01-15","tags":["home"],"created":"2026-12-30T11:20:21Z","updated":"2026-12-30T11:20:21Z"}
```

| Field | Rules |
| ----- | ----- |
| `title` | Required. Trimmed of ASCII whitespace, and must not be blank |
| `done` | `false` for a new task; change it with `PATCH` |
| `priority` | `low`, `normal` (default) or `high` |
| `due` | A calendar date, `YYYY-MM-DD`, or `null` (default). In a `PATCH`, `""` clears it |
| `tags` | Trimmed and lowercased (ASCII only). Blank and repeated tags are dropped; at most 10 may remain, of at most 30 characters each. A `PATCH` replaces them all |
| `id`, `created`, `updated` | Set by the server. Times are UTC in whole seconds. Every successful `PATCH` sets `updated`, even one that changes nothing else |

### Listing tasks

| Parameter | Meaning |
| --------- | ------- |
| `done`, `priority`, `tag` | Only tasks with this value. `tag` is trimmed and lowercased first |
| `q` | Only tasks with this text in the title, ignoring ASCII case |
| `sort` | `id` (default), `title`, `priority`, `due`, `created` or `updated` |
| `order` | `asc` (default) or `desc` |
| `limit` | 1 to 100. No limit by default |
| `offset` | How many tasks to skip. 0 by default |

A task must match every filter. Ties are in id order, whichever way `order` goes. `priority` sorts low, normal, high. `title` sorts by character code, so capitals come before small letters. With `sort=due`, tasks without a due date always come last.

The body is a JSON array. The `X-Total-Count` header says how many tasks matched before `limit` and `offset`.

### Live updates

`GET /tasks/events` stays open and sends an event after each task is added, changed or removed ([server-sent events](https://developer.mozilla.org/en-US/docs/Web/API/Server-sent_events)):

```bash
curl -N localhost:8080/tasks/events
```

```
event: change
data: {"kind":"added","id":1}
```

`kind` is `added`, `changed` or `removed`. In a browser, use `new EventSource("/tasks/events")` and listen for `change`.

Changes made while a client is not connected are not sent again, so fetch `/tasks` each time the stream opens. After 15 seconds without an event the server sends a comment to keep the connection open. A client that falls more than 64 KiB behind, or stops reading for 30 seconds while data waits, is disconnected.

### Web page

`/app` lists, adds, ticks off, renames and deletes tasks, with search, a done filter and sorting. It refreshes when `/tasks/events` reports a change. If that stream is missing or drops, it checks every 10 seconds instead. A hidden tab does neither, and catches up when you return to it.

If the server needs an API key, the page asks for it on the first change. The key is kept in the browser's `sessionStorage`, so it is gone when you close the tab.

### Other websites

A web browser lets any page send requests to `localhost`. So the server answers `403` to changes sent by another website's page, and to every request for a host name other than `localhost`, `127.0.0.1` or `[::1]`. Other websites cannot show `/app` or `/docs` in a frame either. This also means it does not work behind a proxy or tunnel that uses another name.

### API key

Anyone who can reach the server can change tasks, unless you start it with a key:

```bash
API_KEY=change-me blood run
```

`POST`, `PATCH` and `DELETE` under `/tasks` then need the key, and answer `401` without it. All `GET` routes stay open.

```bash
curl -X POST localhost:8080/tasks -H 'authorization: Bearer change-me' -H 'content-type: application/json' -d '{"title":"buy milk"}'
```

In Swagger UI, enter the key under **Authorize**. The key must be visible ASCII characters without spaces; the server does not start with any other value. An empty `API_KEY` is the same as none.

### Request log

The server writes one line to stderr for each request: method, path, status, and the time it took to make the answer.

```text
GET /tasks 200 0.012ms
PATCH /tasks/1 401 0.003ms
```

The query string and headers are never logged. Characters in the path other than visible ASCII are percent-encoded, and paths are cut off after 200 bytes. Requests that the `http` package refuses before they reach the API are not logged, such as malformed ones (`400`), bodies that are too large (`413`) and unknown methods (`501`).

## Command line

`cli.blood` is a client for a running server:

```bash
blood run blood_api_demo.client.main -- list
```

Or build it as a program called `tasks`:

```bash
blood build blood_api_demo.client.main -o tasks
```

```bash
./tasks add "buy milk" --priority high --due 2027-01-15 --tag home --tag shop
./tasks list --no-done --sort due --limit 20
./tasks done 1
```

| Command | Options |
| ------- | ------- |
| `list` | `--done` or `--no-done`, `--priority`, `--tag`, `--q`, `--sort`, `--order`, `--limit`, as in [Listing tasks](#listing-tasks) |
| `add TITLE` | `--priority`, `--due`, `--tag` (repeat it for several tags) |
| `done ID` | |
| `edit ID` | `--title`, `--priority`, `--due` (`""` clears it), `--tag` (replaces all tags; `""` clears them) |
| `rm ID` | |
| `help` | `tasks COMMAND --help` shows the options of one command |

Put `--` before a title that starts with a dash: `./tasks add -- "-5 degrees"`.

| Variable | Meaning |
| -------- | ------- |
| `TASKS_URL` | The server, `http://localhost:8080` by default |
| `API_KEY` | If set, sent to that server as a bearer token. Over `http://` it is not encrypted |

It exits with `1` if the server refuses the request or cannot be reached, and with `2` if the command line or one of these variables is wrong. Errors go to stderr.

## Development

| Command | Description |
| ------- | ----------- |
| `blood check` | Typecheck |
| `blood test` | Run the tests (in memory, no socket) |
| `blood lint` | Lint |
| `blood build` | Compile a binary |

GitHub Actions runs `blood check`, `blood lint` and `blood test` on every pull request and every push to `main` ([`ci.yml`](.github/workflows/ci.yml)). `toolchain` in [`package.blood`](package.blood) sets the Blood version, both there and on your machine. To move to another version, change it, the `setup-blood` commit in `ci.yml`, and run `blood pkg update`.

- [`tasks.blood`](tasks.blood): JSON types, routes, and the rules in front of the store
- [`listing.blood`](listing.blood): filtering, sorting and paging, shared by both stores
- [`store.blood`](store.blood): the store, on disk for the server and in memory for tests
- [`docs.blood`](docs.blood): the OpenAPI document and the Swagger UI page. Update the document when you change a route; tests fail if it disagrees with the code on paths, methods, success statuses, query parameters or field names
- [`docs_assets.blood`](docs_assets.blood): serves the Swagger UI files
- [`vendor/swagger-ui`](vendor/swagger-ui): Swagger UI 5.36.0 as Blood constants, with its licences. [`embed.sh`](vendor/swagger-ui/embed.sh) writes them and says how to change the version
- [`page.blood`](page.blood): the web page, one HTML document with its CSS and JavaScript inline. `blood test` cannot run its script, so check changes in a browser
- [`events.blood`](events.blood): live updates, announced by a layer around the store
- [`local_only.blood`](local_only.blood): keeps other websites out, checked before anything else
- [`auth.blood`](auth.blood): the API key check, a wrapper around the router
- [`request_log.blood`](request_log.blood): the request log, the outermost wrapper
- [`cli.blood`](cli.blood): the command-line client. It has its own namespace, so its `main` stays apart from the server's
- [`main.blood`](main.blood): settings and server start
- `*_tests.blood`: tests

## Third-party code

[`vendor/swagger-ui`](vendor/swagger-ui) contains Swagger UI, copyright SmartBear Software Inc., under the [Apache License 2.0](vendor/swagger-ui/LICENSE) ([notice](vendor/swagger-ui/NOTICE), [licences of the code inside the bundle](vendor/swagger-ui/swagger-ui-bundle.js.LICENSE.txt)). A built binary contains it too, so pass these files on with the binary.
