# frozen_string_literal: true

# Logs tab: log lines saved by DatabaseLogExporter.
class OtLogsController < OtBaseController
  menu_item :ot_traces
  helper :ot_logs

  FILTERS = %w[level q period from to].freeze

  # The list_logs MCP tool; see OtelMcpHook.
  accept_api_auth :index

  def index
    sort_init 'logged_at', 'desc'
    sort_update 'logged_at' => %w[logged_at id]

    scope = filtered_logs
    @log_count = scope.count
    @offset, @limit = api_offset_and_limit if api_request?
    @log_pages = Paginator.new @log_count, @limit || per_page_option, params['page']
    @offset ||= @log_pages.offset
    @logs = scope.reorder(sort_clause).limit(@log_pages.per_page).offset(@offset).to_a
    @stored_traces = OtSpan.where(trace_id: @logs.filter_map(&:trace_id).uniq).distinct.pluck(:trace_id).to_set
  end

  def destroy_all
    scope = params.key?(:ids) ? OtLog.where(id: Array(params[:ids])) : filtered_logs
    count = scope.in_batches(of: 10_000).delete_all
    flash[:notice] = l(:notice_ot_logs_deleted, count: count)
    redirect_to ot_logs_path(filter_params)
  end

  private

  def filtered_logs
    scope = OtLog.all
    lowest = RedmineOtel::LOG_LEVELS[params[:level]]
    scope = scope.where(severity_number: lowest..) if lowest
    from, to = period_range
    scope = scope.where(logged_at: from..to) if from || to
    q = params[:q].to_s.strip
    if q.match?(TRACE_ID)
      scope = scope.where(trace_id: q.downcase)
    elsif q.present?
      pattern = "%#{OtLog.sanitize_sql_like(q)}%"
      scope = scope.where(OtLog.arel_table[:body].matches(pattern))
    end
    scope
  end
end
