# Solid Queue tables, kept in the primary database (the deployment has a single DATABASE_URL).
class CreateSolidQueue < ActiveRecord::Migration[8.1]
  def change
    create_table :solid_queue_jobs do |t|
      t.string :queue_name, null: false
      t.string :class_name, null: false
      t.text :arguments
      t.integer :priority, null: false, default: 0
      t.string :active_job_id
      t.datetime :scheduled_at
      t.datetime :finished_at
      t.string :concurrency_key
      t.bigint :batch_id
      t.timestamps
      t.index :active_job_id, name: 'index_solid_queue_jobs_on_active_job_id'
      t.index :batch_id, name: 'index_solid_queue_jobs_on_batch_id'
      t.index :class_name, name: 'index_solid_queue_jobs_on_class_name'
      t.index :finished_at, name: 'index_solid_queue_jobs_on_finished_at'
      t.index %i[queue_name finished_at], name: 'index_solid_queue_jobs_for_filtering'
      t.index %i[scheduled_at finished_at], name: 'index_solid_queue_jobs_for_alerting'
    end

    create_table :solid_queue_blocked_executions do |t|
      t.bigint :job_id, null: false
      t.string :queue_name, null: false
      t.integer :priority, null: false, default: 0
      t.string :concurrency_key, null: false
      t.datetime :expires_at, null: false
      t.datetime :created_at, null: false
      t.index %i[concurrency_key priority job_id], name: 'index_solid_queue_blocked_executions_for_release'
      t.index %i[expires_at concurrency_key], name: 'index_solid_queue_blocked_executions_for_maintenance'
      t.index :job_id, unique: true, name: 'index_solid_queue_blocked_executions_on_job_id'
    end

    create_table :solid_queue_claimed_executions do |t|
      t.bigint :job_id, null: false
      t.bigint :process_id
      t.datetime :created_at, null: false
      t.index :job_id, unique: true, name: 'index_solid_queue_claimed_executions_on_job_id'
      t.index %i[process_id job_id], name: 'index_solid_queue_claimed_executions_on_process_id_and_job_id'
    end

    create_table :solid_queue_failed_executions do |t|
      t.bigint :job_id, null: false
      t.text :error
      t.datetime :created_at, null: false
      t.index :job_id, unique: true, name: 'index_solid_queue_failed_executions_on_job_id'
    end

    create_table :solid_queue_pauses do |t|
      t.string :queue_name, null: false
      t.datetime :created_at, null: false
      t.index :queue_name, unique: true, name: 'index_solid_queue_pauses_on_queue_name'
    end

    create_table :solid_queue_processes do |t|
      t.string :kind, null: false
      t.datetime :last_heartbeat_at, null: false
      t.bigint :supervisor_id
      t.integer :pid, null: false
      t.string :hostname
      t.text :metadata
      t.datetime :created_at, null: false
      t.string :name, null: false
      t.index :last_heartbeat_at, name: 'index_solid_queue_processes_on_last_heartbeat_at'
      t.index %i[name supervisor_id], unique: true, name: 'index_solid_queue_processes_on_name_and_supervisor_id'
      t.index :supervisor_id, name: 'index_solid_queue_processes_on_supervisor_id'
    end

    create_table :solid_queue_ready_executions do |t|
      t.bigint :job_id, null: false
      t.string :queue_name, null: false
      t.integer :priority, null: false, default: 0
      t.datetime :created_at, null: false
      t.index :job_id, unique: true, name: 'index_solid_queue_ready_executions_on_job_id'
      t.index %i[priority job_id], name: 'index_solid_queue_poll_all'
      t.index %i[queue_name priority job_id], name: 'index_solid_queue_poll_by_queue'
    end

    create_table :solid_queue_recurring_executions do |t|
      t.bigint :job_id, null: false
      t.string :task_key, null: false
      t.datetime :run_at, null: false
      t.datetime :created_at, null: false
      t.index :job_id, unique: true, name: 'index_solid_queue_recurring_executions_on_job_id'
      t.index %i[task_key run_at], unique: true, name: 'index_solid_queue_recurring_executions_on_task_key_and_run_at'
    end

    create_table :solid_queue_recurring_tasks do |t|
      t.string :key, null: false
      t.string :schedule, null: false
      t.string :command, limit: 2048
      t.string :class_name
      t.text :arguments
      t.string :queue_name
      t.integer :priority, default: 0
      t.boolean :static, null: false, default: true
      t.text :description
      t.timestamps
      t.index :key, unique: true, name: 'index_solid_queue_recurring_tasks_on_key'
      t.index :static, name: 'index_solid_queue_recurring_tasks_on_static'
    end

    create_table :solid_queue_scheduled_executions do |t|
      t.bigint :job_id, null: false
      t.string :queue_name, null: false
      t.integer :priority, null: false, default: 0
      t.datetime :scheduled_at, null: false
      t.datetime :created_at, null: false
      t.index :job_id, unique: true, name: 'index_solid_queue_scheduled_executions_on_job_id'
      t.index %i[scheduled_at priority job_id], name: 'index_solid_queue_dispatch_all'
    end

    create_table :solid_queue_semaphores do |t|
      t.string :key, null: false
      t.integer :value, null: false, default: 1
      t.datetime :expires_at, null: false
      t.timestamps
      t.index :expires_at, name: 'index_solid_queue_semaphores_on_expires_at'
      t.index %i[key value], name: 'index_solid_queue_semaphores_on_key_and_value'
      t.index :key, unique: true, name: 'index_solid_queue_semaphores_on_key'
    end

    create_table :solid_queue_batches do |t|
      t.string :active_job_batch_id
      t.string :description
      t.text :on_finish
      t.text :on_success
      t.text :on_failure
      t.text :metadata
      t.integer :total_jobs, null: false, default: 0
      t.integer :completed_jobs, null: false, default: 0
      t.integer :failed_jobs, null: false, default: 0
      t.datetime :enqueued_at
      t.datetime :finished_at
      t.datetime :failed_at
      t.timestamps
      t.index :active_job_batch_id, unique: true, name: 'index_solid_queue_batches_on_active_job_batch_id'
      t.index :finished_at, name: 'index_solid_queue_batches_on_finished_at'
    end

    create_table :solid_queue_batch_executions do |t|
      t.bigint :job_id, null: false
      t.bigint :batch_id, null: false
      t.datetime :created_at, null: false
      t.index :job_id, unique: true, name: 'index_solid_queue_batch_executions_on_job_id'
      t.index :batch_id, name: 'index_solid_queue_batch_executions_on_batch_id'
    end

    %w[blocked claimed failed ready recurring scheduled].each do |kind|
      add_foreign_key :"solid_queue_#{kind}_executions", :solid_queue_jobs, column: :job_id, on_delete: :cascade
    end
    add_foreign_key :solid_queue_batch_executions, :solid_queue_batches, column: :batch_id, on_delete: :cascade
    add_foreign_key :solid_queue_batch_executions, :solid_queue_jobs, column: :job_id, on_delete: :cascade
  end
end
