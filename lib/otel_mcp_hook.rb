# frozen_string_literal: true

# The Traces, Logs and Metrics tabs as redmine_mcp tools, so an AI agent can check Redmine's health.
# Each row is [tool_name, http_method, path, description], as RedmineMcp::RestEndpoint expects.
# Like the tabs, they answer only an administrator's API key; the delete actions are left out.
class OtelMcpHook < Redmine::Hook::Listener
  ENDPOINTS = [
    ['list_traces', :get, '/admin/opentelemetry/traces.json',
     'List Redmine traces, newest first. Put filters inside "query", e.g. {"query":{"type":"requests","errors":"1","period":"24h"}}. type: requests, other, agent (AI agent turns), all. errors: 1 = failed only. period: 1h, 2h, 6h, 12h, 24h, 2d, 7d, custom (then from, to as YYYY-MM-DD). min_duration, max_duration: e.g. 2s. q: text.'],
    ['get_trace', :get, '/admin/opentelemetry/traces/:id.json',
     'Summary of one trace. Pass id (the trace_id) as a top-level argument, not in query.'],
    ['list_logs', :get, '/admin/opentelemetry/logs.json',
     'List Redmine logs, newest first. Put filters inside "query", e.g. {"query":{"level":"error","period":"24h"}}. level: info, warn, error (this level and above). period: 1h, 2h, 6h, 12h, 24h, 2d, 7d, custom (then from, to as YYYY-MM-DD). q: text or trace_id.'],
    ['get_metrics', :get, '/admin/opentelemetry/metrics.json',
     'Summary of one metric: request times, memory, or AI token usage. Put filters inside "query", e.g. {"query":{"name":"gen_ai.client.token.usage","period":"24h"}}. name: gen_ai.client.token.usage (AI tokens per model, total in "total"), http.server.request.duration, process.memory.usage (the reply lists all names). period: 1h, 2h, 6h, 12h, 24h, 2d, 7d, custom (then from, to as YYYY-MM-DD). q: text, e.g. a model name, input or output. Memory is in bytes (1 MB = 1,048,576).']
  ].freeze

  # Hook entry point. redmine_mcp's catalogue merges the returned rows.
  def redmine_mcp_register_tools(context = {})
    ENDPOINTS
  end

  # Lists these tools under this plugin's name on redmine_mcp's settings page.
  def mcp_plugin_id
    :redmine_otel
  end
end
