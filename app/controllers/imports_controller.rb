class ImportsController < ApplicationController
  before_action { authorize! :import, :data }

  def new
    @kind = 'users'
  end

  def create
    @kind = params[:kind].to_s
    file = params[:file]
    return redirect_to new_import_path, alert: t('imports.no_file') unless file.respond_to?(:read) && Importer::KINDS.include?(@kind)

    @result = Importer.new(@kind, file.read, creator: current_user, dry_run: params[:dry_run] == '1',
                                             event_id: params[:event_id].presence).call
    render :new, status: (@result.ok? ? :ok : :unprocessable_content)
  rescue Importer::InvalidFile => e
    redirect_to new_import_path, alert: t("imports.invalid.#{e.message}", default: t('imports.invalid.malformed'))
  end

  def template
    kind = params[:kind].to_s
    return head :not_found unless Importer::KINDS.include?(kind) && kind != 'report'

    send_data Importer.template(kind), type: 'text/csv; charset=utf-8', filename: "cairn-import-#{kind}.csv"
  end
end
