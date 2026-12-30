# blood-api-demo

A small JSON tasks API in [Blood](https://github.com/anomalyco/blood), built on its first-party `http` package. One `service` definition generates the router and a typed client, and Swagger UI shows the docs.

Titles are trimmed of ASCII whitespace. Tasks are kept in memory, so they are gone when the server stops. The server listens on `127.0.0.1` only.

## Requirements

- Blood 0.0.26 (`blood --version`)

## Quick start

```bash
blood run
```

Then open the docs at [http://localhost:8080/docs](http://localhost:8080/docs), where you can also send requests. The page loads Swagger UI from unpkg.com, so it needs an internet connection.

The API is on `http://localhost:8080`. Set `PORT` to use another port:

```bash
PORT=3000 blood run
```

Press Ctrl-C to stop it.

In the Claude desktop app, start and stop the `blood-api-demo` server from the preview; [`.claude/launch.json`](.claude/launch.json) configures it.

## Routes

| Route | Answers | Errors |
| ----- | ------- | ------ |
| `GET /health` | `200` | |
| `GET /` | `302` to `/docs` | |
| `GET /docs` | `200`, Swagger UI | |
| `GET /openapi.json` | `200`, the OpenAPI document | |
| `GET /tasks` | `200`, all tasks; `?done=true` or `?done=false` filters | `400` if `done` is not a boolean |
| `GET /tasks/{id}` | `200` | `404` |
| `POST /tasks` | `201` | `422` invalid JSON, missing or blank title |
| `PATCH /tasks/{id}` | `200`; fields left out keep their value | `404`, `422` |
| `DELETE /tasks/{id}` | `204` | `404` |

```bash
curl -X POST localhost:8080/tasks -H 'content-type: application/json' -d '{"title":"buy milk"}'
```

```bash
curl -X PATCH localhost:8080/tasks/1 -H 'content-type: application/json' -d '{"done":true}'
```

```bash
curl 'localhost:8080/tasks?done=true'
```

## Development

| Command | Description |
| ------- | ----------- |
| `blood check` | Typecheck |
| `blood test` | Run the tests (in memory, no socket) |
| `blood lint` | Lint |
| `blood build` | Compile a binary |

- [`tasks.blood`](tasks.blood): JSON types, routes, and the in-memory implementation
- [`docs.blood`](docs.blood): the OpenAPI document and the Swagger UI page. Update the document when you change a route; a test fails if the two disagree on paths, methods or success statuses
- [`main.blood`](main.blood): port handling and server start
- [`tasks_tests.blood`](tasks_tests.blood): tests
