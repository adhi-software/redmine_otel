# frozen_string_literal: true

module OtTracesHelper
  def ot_time(time)
    time = ot_local(time)
    "#{format_date(time)} #{time.strftime('%H:%M:%S')}"
  end

  def ot_local(time)
    zone = User.current.time_zone
    zone ? time.in_time_zone(zone) : time
  end

  def ot_period_options(value)
    hours = [1, 2, 6, 12, 24].map do |count|
      [count == 1 ? l(:label_ot_last_hour) : l(:label_ot_last_hours, count: count), "#{count}h"]
    end
    days = [2, 7].map { [l(:label_ot_last_days, count: _1), "#{_1}d"] }
    options_for_select([[l(:label_ot_any_time), '']] + hours + days +
                       [[l(:label_ot_custom_range), 'custom']], value)
  end

  def ot_sort_options(value)
    options_for_select([[l(:label_ot_most_recent), 'started_at:desc'],
                        [l(:label_ot_oldest_first), 'started_at'],
                        [l(:label_ot_longest_first), 'duration:desc'],
                        [l(:label_ot_shortest_first), 'duration']], value)
  end

  # Chart.js bubbles: start time (epoch ms) across, duration (ms) up, sized by span count.
  def ot_chart_points(traces, span_counts)
    traces.map do |trace|
      spans = span_counts[trace.trace_id].to_i
      status = [trace.http_status, (l(:label_ot_error) if trace.failed?)].compact.join(' · ')
      { x: (trace.started_at.to_f * 1000).round, y: (trace.duration_us / 1000.0).round(3),
        r: (4 + Math.sqrt(spans) * 0.6).clamp(4, 12).round(1), failed: trace.failed?,
        url: ot_trace_path(trace.trace_id), duration: ot_duration(trace.duration_us),
        details: [trace.name, "#{ot_time(trace.started_at)} · #{l(:label_ot_x_spans, count: spans)}",
                  status.presence].compact }
    end
  end

  def ot_zone_name
    (User.current.time_zone || Time.zone).tzinfo.name
  end

  def ot_duration(us)
    ms = us.to_i / 1000.0
    return "#{(ms / 1000).round(2)} s" if ms >= 1000

    "#{ms.round(ms < 10 ? 2 : 1)} ms"
  end

  def ot_span_hint(span)
    attributes = span.span_attributes
    hint = attributes['db.statement'] || attributes['identifier'] || attributes['code.filepath']
    hint ||= span.target unless span.root?
    hint&.delete_prefix("#{Rails.root}/")&.truncate(200)
  end

  # Waterfall axis ticks as [percent, offset label].
  def ot_ticks(duration_us)
    [0, 25, 50, 75, 100].map { [_1, _1.zero? ? '0' : ot_duration(duration_us * _1 / 100)] }
  end

  def ot_bar_style(span, started_at, duration_us)
    total = [duration_us, 1].max.to_f
    left = (span.started_at - started_at) * 1_000_000 / total * 100
    width = [span.duration_us / total * 100, 0.3].max
    "left: #{left.round(2)}%; width: #{[width, 100 - left].min.round(2)}%;"
  end

  def ot_value(value)
    text = value.is_a?(Array) ? value.join(', ') : value.to_s
    text.include?("\n") || text.length > 120 ? content_tag(:pre, text) : text
  end

  # Limits for the JSON API, which answers an AI agent's MCP tools (see OtelMcpHook): a page can run
  # hundreds of queries, so a trace is summed up rather than listed span by span.
  API_SPANS = 15
  API_STATEMENTS = 10
  API_LOG_LENGTH = 2000

  def ot_ms(us) = (us.to_i / 1000.0).round(2)

  def ot_api_span(span, started_at)
    { name: span.name, category: span.category, detail: ot_span_hint(span), http_status: span.http_status,
      start_ms: ot_ms((span.started_at - started_at) * 1_000_000), duration_ms: ot_ms(span.duration_us) }.compact
  end

  # A failed span with the exception it recorded, if any.
  def ot_api_failure(span, started_at)
    exception = span.events.find { _1['name'] == 'exception' }&.dig('attributes') || {}
    ot_api_span(span, started_at).merge(status: span.status_message, exception: exception['exception.type'],
                                        message: exception['exception.message']&.truncate(500)).compact
  end

  def ot_api_slowest(spans, started_at)
    spans.reject(&:root?).max_by(API_SPANS, &:duration_us).map { ot_api_span(_1, started_at) }
  end

  def ot_api_failures(spans, started_at)
    spans.select(&:failed?).first(API_SPANS).map { ot_api_failure(_1, started_at) }
  end

  # The statements that took the most time in all; a high count for one statement points at N+1 queries.
  def ot_api_statements(spans)
    spans.select { _1.category == 'sql' }.group_by { ot_span_hint(_1) }.map do |statement, group|
      { statement: statement, count: group.size, duration_ms: ot_ms(group.sum(&:duration_us)) }
    end.max_by(API_STATEMENTS) { _1[:duration_ms] }
  end

  def ot_api_log(log)
    { logged_at: log.logged_at.xmlschema(3), level: log.level, message: log.body.to_s.strip.truncate(API_LOG_LENGTH),
      trace_id: log.trace_id }.compact
  end
end
