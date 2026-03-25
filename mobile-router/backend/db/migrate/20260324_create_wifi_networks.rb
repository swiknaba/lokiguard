# typed: false
# frozen_string_literal: true

Sequel.migration do
  change do
    create_table(:wifi_networks) do
      String :id, null: false, primary_key: true
      column :ssid, :text, null: false, unique: true
      column :password, :text, null: true
      column :regulatory_domain, :text, null: false, default: "DE"
      column :created_at, "timestamp with time zone", null: false, default: Sequel.lit("now()")
      column :updated_at, "timestamp with time zone", null: false, default: Sequel.lit("now()")
    end
  end
end
