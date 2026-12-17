# frozen_string_literal: true

# The Traces, Logs and Metrics tabs as redmine_mcp tools, so an AI agent can check Redmine's health.
# Each row is [tool_name, http_method, path, description], as RedmineMcp::RestEndpoint expects.
# Like the tabs, they answer only an administrator's API key; the delete actions are left out.
class OtelMcpHook < Redmine::Hook::Listener
  ENDPOINTS = [
    ['list_traces', :get, '/admin/opentelemetry/traces.json',
     'List Redmine traces. query: type (requests, other, agent = AI agent turns, all), q (text), period (1h, 6h, 24h, 7d, custom), from, to (YYYY-MM-DD), min_duration, max_duration (e.g. 2s), errors (1).'],
    ['get_trace', :get, '/admin/opentelemetry/traces/:id.json',
     'Summary of one trace. id: trace_id.'],
    ['list_logs', :get, '/admin/opentelemetry/logs.json',
     'List Redmine logs. query: level (info, warn, error), q (text or trace_id), period (1h, 6h, 24h, 7d, custom), from, to (YYYY-MM-DD).'],
    ['get_metrics', :get, '/admin/opentelemetry/metrics.json',
     'Summary of one metric: request times, memory, or AI token usage. query: name (gen_ai.client.token.usage = AI tokens per model, total in "total"; http.server.request.duration; process.memory.usage; the reply lists all names), q (text, e.g. a model name, input or output), period (1h, 6h, 24h, 7d, custom), from, to (YYYY-MM-DD). Memory in bytes (1 MB = 1,048,576 bytes).']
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
