# Tables for Solid Queue, in the app's own database: a job is saved together with
# the change that caused it, or not at all. The gem's tables use bigint keys; here
# they are UUID v7 like everything else. Solid Queue only sorts by them, and they
# sort by creation time.
class CreateJobQueue < ActiveRecord::Migration[8.1]
  def change
    queue_table :jobs do |t|
      t.string :queue_name, null: false
      t.string :class_name, null: false, index: true
      t.text :arguments
      t.integer :priority, null: false, default: 0
      t.string :active_job_id, index: true
      t.datetime :scheduled_at
      t.datetime :finished_at, index: true
      t.string :concurrency_key
      t.uuid :batch_id, index: true
      t.timestamps
      t.index %i[queue_name finished_at], name: "index_solid_queue_jobs_for_filtering"
      t.index %i[scheduled_at finished_at], name: "index_solid_queue_jobs_for_alerting"
    end

    # A job has one row in the table that matches its state.
    execution_table :ready do |t|
      t.string :queue_name, null: false
      t.integer :priority, null: false, default: 0
      t.index %i[priority job_id], name: "index_solid_queue_poll_all"
      t.index %i[queue_name priority job_id], name: "index_solid_queue_poll_by_queue"
    end

    execution_table :scheduled do |t|
      t.string :queue_name, null: false
      t.integer :priority, null: false, default: 0
      t.datetime :scheduled_at, null: false
      t.index %i[scheduled_at priority job_id], name: "index_solid_queue_dispatch_all"
    end

    execution_table :claimed do |t|
      t.uuid :process_id
      t.index %i[process_id job_id], name: "index_solid_queue_claimed_executions_on_process_id_and_job_id"
    end

    execution_table :blocked do |t|
      t.string :queue_name, null: false
      t.integer :priority, null: false, default: 0
      t.string :concurrency_key, null: false
      t.datetime :expires_at, null: false
      t.index %i[concurrency_key priority job_id], name: "index_solid_queue_blocked_executions_for_release"
      t.index %i[expires_at concurrency_key], name: "index_solid_queue_blocked_executions_for_maintenance"
    end

    execution_table(:failed) { |t| t.text :error }

    execution_table :recurring do |t|
      t.string :task_key, null: false
      t.datetime :run_at, null: false
      t.index %i[task_key run_at], unique: true, name: "index_solid_queue_recurring_executions_on_task_key_and_run_at"
    end

    queue_table :recurring_tasks do |t|
      t.string :key, null: false, index: { unique: true }
      t.string :schedule, null: false
      t.string :command, limit: 2048
      t.string :class_name
      t.text :arguments
      t.string :queue_name
      t.integer :priority, default: 0
      t.boolean :static, null: false, default: true, index: true
      t.text :description
      t.timestamps
    end

    queue_table :processes do |t|
      t.string :kind, null: false
      t.string :name, null: false
      t.datetime :last_heartbeat_at, null: false, index: true
      t.uuid :supervisor_id, index: true
      t.integer :pid, null: false
      t.string :hostname
      t.text :metadata
      t.datetime :created_at, null: false
      t.index %i[name supervisor_id], unique: true, name: "index_solid_queue_processes_on_name_and_supervisor_id"
    end

    queue_table :pauses do |t|
      t.string :queue_name, null: false, index: { unique: true }
      t.datetime :created_at, null: false
    end

    queue_table :semaphores do |t|
      t.string :key, null: false, index: { unique: true }
      t.integer :value, null: false, default: 1
      t.datetime :expires_at, null: false, index: true
      t.timestamps
      t.index %i[key value], name: "index_solid_queue_semaphores_on_key_and_value"
    end

    queue_table :batches do |t|
      t.string :active_job_batch_id, index: { unique: true }
      t.string :description
      t.text :on_finish
      t.text :on_success
      t.text :on_failure
      t.text :metadata
      t.integer :total_jobs, null: false, default: 0
      t.integer :completed_jobs, null: false, default: 0
      t.integer :failed_jobs, null: false, default: 0
      t.datetime :enqueued_at
      t.datetime :finished_at, index: true
      t.datetime :failed_at
      t.timestamps
    end

    execution_table :batch do |t|
      t.references :batch, type: :uuid, null: false, foreign_key: { to_table: :solid_queue_batches, on_delete: :cascade }
    end
  end

  private

  def queue_table(name, &) = create_table("solid_queue_#{name}", id: :uuid, default: -> { "uuidv7()" }, &)

  def execution_table(state)
    queue_table "#{state}_executions" do |t|
      t.references :job, type: :uuid, null: false, index: { unique: true }, foreign_key: { to_table: :solid_queue_jobs, on_delete: :cascade }
      t.datetime :created_at, null: false
      yield t
    end
  end
end
