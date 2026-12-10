import { test } from "node:test";
import assert from "node:assert/strict";

import {
  MODERN_VERSION,
  LEGACY_VERSION,
  buildRequest,
  encodeHeaderValue,
  extractMcpParamHeaders,
  filterTools,
  parseSse,
  parseHttpResponse,
  detectEra,
  selectModernVersion,
  McpSession,
  McpError,
} from "./mcp-client.mjs";

const clientInfo = { name: "pwa-plus-mcp-test", version: "1.0.0" };

test("modern tools/list request uses modern headers and _meta", () => {
  const { headers, body } = buildRequest({
    era: "modern",
    version: MODERN_VERSION,
    id: 7,
    method: "tools/list",
    params: {},
    clientInfo,
  });

  assert.equal(headers["Content-Type"], "application/json");
  assert.equal(headers["Accept"], "application/json, text/event-stream");
  assert.equal(headers["MCP-Protocol-Version"], MODERN_VERSION);
  assert.equal(headers["Mcp-Method"], "tools/list");

  assert.deepEqual(JSON.parse(body), {
    jsonrpc: "2.0",
    id: 7,
    method: "tools/list",
    params: {
      _meta: {
        "io.modelcontextprotocol/protocolVersion": MODERN_VERSION,
        "io.modelcontextprotocol/clientInfo": clientInfo,
        "io.modelcontextprotocol/clientCapabilities": {},
      },
    },
  });
});

test("modern tools/call request carries Mcp-Name and x-mcp-header parameters", () => {
  const tool = {
    name: "echo",
    inputSchema: {
      type: "object",
      properties: {
        region: { type: "string", "x-mcp-header": "Region" },
        text: { type: "string" },
        nested: {
          type: "object",
          properties: {
            count: { type: "integer", "x-mcp-header": "Count" },
            flag: { type: "boolean", "x-mcp-header": "Flag" },
          },
        },
      },
    },
  };
  const args = {
    region: "us-west1",
    text: "hi",
    nested: { count: 42, flag: true },
  };

  const { headers, body } = buildRequest({
    era: "modern",
    version: MODERN_VERSION,
    id: 8,
    method: "tools/call",
    params: { name: "echo", arguments: args },
    name: "echo",
    tool,
    args,
    clientInfo,
  });

  assert.equal(headers["Mcp-Name"], "echo");
  assert.equal(headers["Mcp-Param-Region"], "us-west1");
  assert.equal(headers["Mcp-Param-Count"], "42");
  assert.equal(headers["Mcp-Param-Flag"], "true");

  const parsed = JSON.parse(body);
  assert.equal(parsed.params.name, "echo");
  assert.deepEqual(parsed.params.arguments, args);
  assert.equal(
    parsed.params._meta["io.modelcontextprotocol/protocolVersion"],
    MODERN_VERSION,
  );
});

test("legacy initialize omits MCP-Protocol-Version and sends the handshake params", () => {
  const { headers, body } = buildRequest({
    era: "legacy",
    version: LEGACY_VERSION,
    id: 1,
    method: "initialize",
    params: {
      protocolVersion: LEGACY_VERSION,
      capabilities: {},
      clientInfo,
    },
    clientInfo,
  });

  assert.equal(headers["MCP-Protocol-Version"], undefined);
  assert.equal(headers["Mcp-Session-Id"], undefined);
  assert.equal(
    JSON.parse(body).params.protocolVersion,
    LEGACY_VERSION,
  );
});

test("legacy subsequent requests carry the negotiated version and session id", () => {
  const { headers } = buildRequest({
    era: "legacy",
    version: LEGACY_VERSION,
    sessionId: "s-1",
    id: 2,
    method: "tools/list",
    params: {},
    clientInfo,
  });

  assert.equal(headers["MCP-Protocol-Version"], LEGACY_VERSION);
  assert.equal(headers["Mcp-Session-Id"], "s-1");
});

test("legacy notifications/initialized has no id and no params", () => {
  const { body } = buildRequest({
    era: "legacy",
    version: LEGACY_VERSION,
    sessionId: "s-1",
    id: null,
    method: "notifications/initialized",
    notification: true,
    clientInfo,
  });

  assert.deepEqual(JSON.parse(body), {
    jsonrpc: "2.0",
    method: "notifications/initialized",
  });
});

test("header values use the base64 sentinel only when needed", () => {
  assert.equal(encodeHeaderValue("us-west1"), "us-west1");
  assert.equal(encodeHeaderValue("Hello, 世界"), "=?base64?SGVsbG8sIOS4lueVjA==?=");
  assert.equal(encodeHeaderValue(" padded "), "=?base64?IHBhZGRlZCA=?=");
  assert.equal(
    encodeHeaderValue("=?base64?literal?="),
    "=?base64?PT9iYXNlNjQ/bGl0ZXJhbD89?=",
  );
});

test("extractMcpParamHeaders walks properties only", () => {
  const tool = {
    name: "t",
    inputSchema: {
      type: "object",
      properties: {
        a: { type: "string", "x-mcp-header": "A" },
        nested: {
          type: "object",
          properties: {
            n: { type: "integer", "x-mcp-header": "N" },
          },
        },
        list: {
          type: "array",
          items: {
            type: "object",
            properties: {
              hidden: { type: "string", "x-mcp-header": "Hidden" },
            },
          },
        },
      },
    },
  };

  const { headers, errors } = extractMcpParamHeaders(tool, {
    a: "x",
    nested: { n: 3 },
    list: [{ hidden: "no" }],
  });

  assert.deepEqual(headers, { "Mcp-Param-A": "x", "Mcp-Param-N": "3" });
  assert.deepEqual(errors, []);
});

test("filterTools rejects invalid x-mcp-header definitions", () => {
  const good = {
    name: "good",
    inputSchema: {
      type: "object",
      properties: { x: { type: "string", "x-mcp-header": "X" } },
    },
  };
  const numberType = {
    name: "numberType",
    inputSchema: {
      type: "object",
      properties: { x: { type: "number", "x-mcp-header": "X" } },
    },
  };
  const duplicate = {
    name: "duplicate",
    inputSchema: {
      type: "object",
      properties: {
        a: { type: "string", "x-mcp-header": "X" },
        b: { type: "string", "x-mcp-header": "x" },
      },
    },
  };
  const underItems = {
    name: "underItems",
    inputSchema: {
      type: "object",
      properties: {
        list: {
          type: "array",
          items: {
            type: "object",
            properties: {
              x: { type: "string", "x-mcp-header": "X" },
            },
          },
        },
      },
    },
  };

  const { tools, rejected } = filterTools([
    good,
    numberType,
    duplicate,
    underItems,
  ]);

  assert.deepEqual(tools.map((tool) => tool.name), ["good"]);
  assert.equal(rejected.length, 3);
  assert.deepEqual(
    rejected.map((item) => item.name).sort(),
    ["duplicate", "numberType", "underItems"],
  );
});

test("parseSse reads events, joins data lines and ignores comments", () => {
  const text = [
    ": keepalive",
    "event: message",
    "id: 1",
    'data: {"jsonrpc":"2.0",',
    'data: "id":1}',
    "",
    "data: second",
    "",
  ].join("\n");

  const events = parseSse(text);

  assert.equal(events.length, 2);
  assert.deepEqual(events[0], {
    event: "message",
    id: "1",
    data: '{"jsonrpc":"2.0",\n"id":1}',
  });
  assert.deepEqual(events[1], { event: null, id: null, data: "second" });
});

test("parseSse handles CRLF and empty-data priming events", () => {
  const events = parseSse("id: 9\r\ndata:\r\n\r\n");
  assert.deepEqual(events, [{ event: null, id: "9", data: "" }]);
});

test("parseSse keeps a final event without a trailing blank line", () => {
  const events = parseSse('data: {"ok":true}');
  assert.deepEqual(events, [
    { event: null, id: null, data: '{"ok":true}' },
  ]);
});

test("parseHttpResponse extracts a JSON-RPC response from JSON", () => {
  const parsed = parseHttpResponse({
    status: 200,
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({ jsonrpc: "2.0", id: 1, result: { tools: [] } }),
    requestId: 1,
  });

  assert.equal(parsed.kind, "json");
  assert.deepEqual(parsed.response.result, { tools: [] });
});

test("parseHttpResponse finds the matching response in an SSE body", () => {
  const body = [
    "event: message",
    'data: {"jsonrpc":"2.0","method":"notifications/progress","params":{"progress":1}}',
    "",
    "event: message",
    'data: {"jsonrpc":"2.0","id":2,"result":{"ok":true}}',
    "",
  ].join("\n");

  const parsed = parseHttpResponse({
    status: 200,
    headers: { "content-type": "text/event-stream" },
    body,
    requestId: 2,
  });

  assert.equal(parsed.kind, "sse");
  assert.equal(parsed.messages.length, 2);
  assert.equal(parsed.response.result.ok, true);
});

test("parseHttpResponse reports no response when the stream has none", () => {
  const parsed = parseHttpResponse({
    status: 200,
    headers: { "content-type": "text/event-stream" },
    body: 'data: {"jsonrpc":"2.0","method":"notifications/progress"}\n\n',
    requestId: 3,
  });

  assert.equal(parsed.response, null);
});

test("parseHttpResponse treats an empty 202 as empty", () => {
  const parsed = parseHttpResponse({
    status: 202,
    headers: {},
    body: "",
    requestId: null,
  });

  assert.equal(parsed.kind, "empty");
  assert.equal(parsed.response, null);
});

test("parseHttpResponse sniffs SSE when the server omits Content-Type", () => {
  const parsed = parseHttpResponse({
    status: 200,
    headers: {},
    body: 'data: {"jsonrpc":"2.0","id":5,"result":{}}\n\n',
    requestId: 5,
  });

  assert.equal(parsed.kind, "sse");
  assert.ok(parsed.response);
});

test("selectModernVersion only accepts the modern revision", () => {
  assert.equal(selectModernVersion([MODERN_VERSION]), MODERN_VERSION);
  assert.equal(selectModernVersion([LEGACY_VERSION]), null);
  assert.equal(selectModernVersion([]), null);
});

test("detectEra recognises a modern discover result", () => {
  const parsed = parseHttpResponse({
    status: 200,
    headers: { "content-type": "application/json" },
    body: JSON.stringify({
      jsonrpc: "2.0",
      id: 1,
      result: { resultType: "complete", supportedVersions: [MODERN_VERSION] },
    }),
    requestId: 1,
  });

  const detected = detectEra({ status: 200, parsed });
  assert.equal(detected.era, "modern");
  assert.equal(detected.version, MODERN_VERSION);
});

test("detectEra negotiates a modern version from -32022", () => {
  const parsed = parseHttpResponse({
    status: 400,
    headers: { "content-type": "application/json" },
    body: JSON.stringify({
      jsonrpc: "2.0",
      id: 1,
      error: { code: -32022, data: { supported: [MODERN_VERSION] } },
    }),
    requestId: 1,
  });

  const detected = detectEra({ status: 400, parsed });
  assert.equal(detected.era, "modern");
  assert.equal(detected.version, MODERN_VERSION);
});

test("detectEra falls back to legacy when no modern version is supported", () => {
  const parsed = parseHttpResponse({
    status: 400,
    headers: { "content-type": "application/json" },
    body: JSON.stringify({
      jsonrpc: "2.0",
      id: 1,
      error: { code: -32022, data: { supported: [LEGACY_VERSION] } },
    }),
    requestId: 1,
  });

  const detected = detectEra({ status: 400, parsed });
  assert.equal(detected.era, "legacy");
});

test("detectEra treats a non-modern 4xx as legacy", () => {
  const parsed = parseHttpResponse({
    status: 404,
    headers: { "content-type": "application/json" },
    body: JSON.stringify({
      jsonrpc: "2.0",
      id: 1,
      error: { code: -32601, message: "Method not found" },
    }),
    requestId: 1,
  });

  const detected = detectEra({ status: 404, parsed });
  assert.equal(detected.era, "legacy");
});

test("detectEra does not treat auth failures as legacy", () => {
  const detected = detectEra({
    status: 401,
    parsed: parseHttpResponse({
      status: 401,
      headers: {},
      body: "",
      requestId: 1,
    }),
  });

  assert.equal(detected.era, "unknown");
});

function jsonResponse(id, result, { status = 200, headers = {} } = {}) {
  return {
    status,
    headers: { "content-type": "application/json", ...headers },
    body: JSON.stringify({ jsonrpc: "2.0", id, result }),
  };
}

function jsonRpcError(id, error, { status = 200, headers = {} } = {}) {
  return {
    status,
    headers: { "content-type": "application/json", ...headers },
    body: JSON.stringify({ jsonrpc: "2.0", id, error }),
  };
}

test("McpSession detects modern, lists tools and calls one with Mcp-Name", async () => {
  const requests = [];
  const transport = async (req) => {
    const message = JSON.parse(req.body);
    requests.push({ message, headers: req.headers, body: req.body });

    switch (message.method) {
      case "server/discover":
        return jsonResponse(message.id, {
          resultType: "complete",
          supportedVersions: [MODERN_VERSION],
          capabilities: { tools: {} },
          _meta: {
            "io.modelcontextprotocol/serverInfo": { name: "S", version: "1" },
          },
          ttlMs: 1,
          cacheScope: "public",
        });
      case "tools/list":
        return jsonResponse(message.id, {
          resultType: "complete",
          tools: [
            {
              name: "echo",
              inputSchema: {
                type: "object",
                properties: {
                  region: { type: "string", "x-mcp-header": "Region" },
                },
              },
            },
          ],
          ttlMs: 1,
          cacheScope: "public",
        });
      case "tools/call":
        return jsonResponse(message.id, {
          resultType: "complete",
          content: [{ type: "text", text: "ok" }],
        });
      default:
        throw new Error(`unexpected method ${message.method}`);
    }
  };

  const session = new McpSession({
    endpoint: "https://example.test/mcp",
    transport,
    clientInfo,
  });

  await session.connect();
  assert.equal(session.state.era, "modern");
  assert.equal(session.state.version, MODERN_VERSION);

  const { tools } = await session.listTools();
  assert.deepEqual(tools.map((tool) => tool.name), ["echo"]);

  const result = await session.callTool("echo", { region: "eu" });
  assert.equal(result.content[0].text, "ok");

  const call = requests.find((item) => item.message.method === "tools/call");
  assert.equal(call.headers["Mcp-Name"], "echo");
  assert.equal(call.headers["Mcp-Param-Region"], "eu");
  assert.equal(call.headers["Mcp-Method"], "tools/call");
  assert.equal(
    call.message.params._meta["io.modelcontextprotocol/protocolVersion"],
    MODERN_VERSION,
  );
});

test("McpSession falls back to legacy initialize and keeps the session id", async () => {
  const requests = [];
  const transport = async (req) => {
    const message = JSON.parse(req.body);
    requests.push({ message, headers: req.headers });

    if (message.method === "server/discover") {
      return jsonRpcError(
        message.id,
        { code: -32601, message: "Method not found" },
        { status: 404 },
      );
    }
    if (message.method === "initialize") {
      return jsonResponse(
        message.id,
        {
          protocolVersion: LEGACY_VERSION,
          capabilities: { tools: {} },
          serverInfo: { name: "L", version: "1" },
        },
        { headers: { "mcp-session-id": "sess-1" } },
      );
    }
    if (message.method === "notifications/initialized") {
      assert.equal(message.id, undefined);
      return { status: 202, headers: {}, body: "" };
    }
    if (message.method === "tools/list") {
      return jsonResponse(message.id, {
        tools: [{ name: "echo", inputSchema: { type: "object", properties: {} } }],
      });
    }
    throw new Error(`unexpected method ${message.method}`);
  };

  const session = new McpSession({
    endpoint: "https://legacy.test/mcp",
    transport,
    clientInfo,
  });

  await session.connect();
  assert.equal(session.state.era, "legacy");
  assert.equal(session.state.sessionId, "sess-1");

  await session.listTools();

  const init = requests.find((item) => item.message.method === "initialize");
  assert.equal(init.headers["MCP-Protocol-Version"], undefined);
  assert.equal(init.headers["Mcp-Session-Id"], undefined);
  assert.equal(init.message.params.protocolVersion, LEGACY_VERSION);

  const list = requests.find((item) => item.message.method === "tools/list");
  assert.equal(list.headers["Mcp-Session-Id"], "sess-1");
  assert.equal(list.headers["MCP-Protocol-Version"], LEGACY_VERSION);
});

test("McpSession follows tools/list cursors", async () => {
  let listCalls = 0;
  const transport = async (req) => {
    const message = JSON.parse(req.body);
    if (message.method === "server/discover") {
      return jsonResponse(message.id, {
        resultType: "complete",
        supportedVersions: [MODERN_VERSION],
        capabilities: {},
        ttlMs: 1,
        cacheScope: "public",
      });
    }
    if (message.method === "tools/list") {
      listCalls += 1;
      if (listCalls === 1) {
        assert.equal(message.params.cursor, undefined);
        return jsonResponse(message.id, {
          resultType: "complete",
          tools: [{ name: "a", inputSchema: { type: "object", properties: {} } }],
          nextCursor: "p2",
          ttlMs: 1,
          cacheScope: "public",
        });
      }
      assert.equal(message.params.cursor, "p2");
      return jsonResponse(message.id, {
        resultType: "complete",
        tools: [{ name: "b", inputSchema: { type: "object", properties: {} } }],
        ttlMs: 1,
        cacheScope: "public",
      });
    }
    throw new Error(`unexpected method ${message.method}`);
  };

  const session = new McpSession({
    endpoint: "https://example.test/mcp",
    transport,
    clientInfo,
  });

  await session.connect();
  const { tools } = await session.listTools();

  assert.deepEqual(tools.map((tool) => tool.name), ["a", "b"]);
  assert.equal(listCalls, 2);
});

test("McpSession reports when an SSE stream never contains the response", async () => {
  const transport = async (req) => {
    const message = JSON.parse(req.body);
    if (message.method === "server/discover") {
      return jsonResponse(message.id, {
        resultType: "complete",
        supportedVersions: [MODERN_VERSION],
        capabilities: {},
        ttlMs: 1,
        cacheScope: "public",
      });
    }
    if (message.method === "tools/list") {
      return jsonResponse(message.id, {
        resultType: "complete",
        tools: [{ name: "slow", inputSchema: { type: "object", properties: {} } }],
        ttlMs: 1,
        cacheScope: "public",
      });
    }
    if (message.method === "tools/call") {
      return {
        status: 200,
        headers: { "content-type": "text/event-stream" },
        body: 'data: {"jsonrpc":"2.0","method":"notifications/progress","params":{"progress":1}}\n\n',
      };
    }
    throw new Error(`unexpected method ${message.method}`);
  };

  const session = new McpSession({
    endpoint: "https://example.test/mcp",
    transport,
    clientInfo,
  });

  await session.connect();
  await session.listTools();

  await assert.rejects(
    () => session.callTool("slow", {}),
    (error) => error instanceof McpError && error.kind === "no-response",
  );
});

test("McpSession classifies a transport timeout", async () => {
  const transport = async () => {
    throw new Error("HTTP request failed: The request timed out.");
  };

  const session = new McpSession({
    endpoint: "https://example.test/mcp",
    transport,
    clientInfo,
  });

  await assert.rejects(
    () => session.connect(),
    (error) => error instanceof McpError && error.kind === "timeout",
  );
});

test("McpSession surfaces rejected tool definitions", async () => {
  const transport = async (req) => {
    const message = JSON.parse(req.body);
    if (message.method === "server/discover") {
      return jsonResponse(message.id, {
        resultType: "complete",
        supportedVersions: [MODERN_VERSION],
        capabilities: {},
        ttlMs: 1,
        cacheScope: "public",
      });
    }
    if (message.method === "tools/list") {
      return jsonResponse(message.id, {
        resultType: "complete",
        tools: [
          { name: "good", inputSchema: { type: "object", properties: {} } },
          {
            name: "bad",
            inputSchema: {
              type: "object",
              properties: { x: { type: "number", "x-mcp-header": "X" } },
            },
          },
        ],
        ttlMs: 1,
        cacheScope: "public",
      });
    }
    throw new Error(`unexpected method ${message.method}`);
  };

  const session = new McpSession({
    endpoint: "https://example.test/mcp",
    transport,
    clientInfo,
  });

  await session.connect();
  const { tools, rejected } = await session.listTools();

  assert.deepEqual(tools.map((tool) => tool.name), ["good"]);
  assert.equal(rejected.length, 1);
  assert.equal(rejected[0].name, "bad");
});

test("McpSession re-initializes once when a legacy session expires", async () => {
  let initCount = 0;
  let listCount = 0;
  const transport = async (req) => {
    const message = JSON.parse(req.body);

    if (message.method === "server/discover") {
      return jsonRpcError(message.id, { code: -32601 }, { status: 404 });
    }
    if (message.method === "initialize") {
      initCount += 1;
      return jsonResponse(
        message.id,
        {
          protocolVersion: LEGACY_VERSION,
          capabilities: {},
          serverInfo: {},
        },
        { headers: { "mcp-session-id": `sess-${initCount}` } },
      );
    }
    if (message.method === "notifications/initialized") {
      return { status: 202, headers: {}, body: "" };
    }
    if (message.method === "tools/list") {
      listCount += 1;
      if (listCount === 1) {
        return jsonRpcError(
          message.id,
          { code: -32600, message: "Session expired" },
          { status: 404 },
        );
      }
      return jsonResponse(message.id, {
        tools: [{ name: "a", inputSchema: { type: "object", properties: {} } }],
      });
    }
    throw new Error(`unexpected method ${message.method}`);
  };

  const session = new McpSession({
    endpoint: "https://legacy.test/mcp",
    transport,
    clientInfo,
  });

  await session.connect();
  assert.equal(session.state.sessionId, "sess-1");

  const { tools } = await session.listTools();
  assert.deepEqual(tools.map((tool) => tool.name), ["a"]);
  assert.equal(initCount, 2);
  assert.equal(session.state.sessionId, "sess-2");
});

test("buildRequest rejects an x-mcp-header value it cannot convert", () => {
  const tool = {
    name: "t",
    inputSchema: {
      type: "object",
      properties: { n: { type: "integer", "x-mcp-header": "N" } },
    },
  };

  assert.throws(
    () =>
      buildRequest({
        era: "modern",
        version: MODERN_VERSION,
        id: 9,
        method: "tools/call",
        params: { name: "t", arguments: { n: "5" } },
        name: "t",
        tool,
        args: { n: "5" },
        clientInfo,
      }),
    /x-mcp-header/,
  );
});

test("modern resources/read derives Mcp-Name from params.uri", () => {
  const { headers } = buildRequest({
    era: "modern",
    version: MODERN_VERSION,
    id: 10,
    method: "resources/read",
    params: { uri: "file:///x" },
    clientInfo,
  });

  assert.equal(headers["Mcp-Name"], "file:///x");
});

test("detectEra does not treat rate limiting as a legacy signal", () => {
  const detected = detectEra({
    status: 429,
    parsed: parseHttpResponse({
      status: 429,
      headers: {},
      body: "",
      requestId: 1,
    }),
  });

  assert.equal(detected.era, "unknown");
});

test("McpSession enforces a wall-clock timeout when the transport never settles", async () => {
  const transport = () => new Promise(() => {});
  const session = new McpSession({
    endpoint: "https://example.test/mcp",
    transport,
    clientInfo,
    timeouts: { discover: 20 },
  });

  await assert.rejects(
    () => session.connect(),
    (error) => error instanceof McpError && error.kind === "timeout",
  );
});
