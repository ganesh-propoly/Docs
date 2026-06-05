# Guarantor guarantee report per agent → CSV
#
# Rails console:
#   load Rails.root.join('scripts/guarantor_guarantee_agent_report.rb')
#
# Or:
#   rails runner scripts/guarantor_guarantee_agent_report.rb

require 'csv'

OUTPUT_PATH = Rails.root.join('tmp', "guarantor_guarantee_agent_report_#{Time.current.utc.strftime('%Y%m%dT%H%M%SZ')}.csv")

HEADERS = [
  'Agent Name',
  'Registered Interest',
  'Eligible',
  'Policy Number',
  'Policy Status'
].freeze

def rows_for_current_agent
  return [] unless TenantConfig.get('GUARANTOR_GUARANTEE_ENABLED') == 'true'

  agent = TenantConfig.cur_tenant[0]
  registered = GuarantorGuaranteeInterest.count

  eligible = Tenant.joins(:reference, offer: :deal)
                   .where(tenant_references: { guarantee_available: true })
                   .where.not(id: GuarantorGuaranteePolicy.where(policy_status: 'active').select(:tenant_id))
                   .distinct
                   .count

  paid_policies = GuarantorGuaranteePolicy.with_succeeded_payment.order(:policy_number)

  if paid_policies.any?
    paid_policies.map do |policy|
      [agent, registered, eligible, policy.policy_number, policy.policy_status]
    end
  else
    [[agent, registered, eligible, nil, nil]]
  end
end

rows = TenantConfig.run_for_all { rows_for_current_agent }.compact.flat_map { |entry| entry[:result] }

CSV.open(OUTPUT_PATH, 'w') { |csv| csv << HEADERS; rows.each { |row| csv << row } }

puts "Written: #{OUTPUT_PATH} (#{rows.size} rows)"



docker cp $(docker ps -q):/tmp/guarantor_guarantee_agent_report_20260605T112006Z.csv .

scp -i ~/.ssh/propoly_prod_elasticbeankstalk_giulio.pem \
ec2-user@3.253.48.25:/home/ec2-user/guarantor_guarantee_agent_report_20260605T112006Z.csv .
