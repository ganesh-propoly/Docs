# frozen_string_literal: true

# Usage:
#   bundle exec rails runner scripts/guarantor_guarantee_interest_report.rb

def eligible_to_purchase?(tenant)
  tenant&.guarantee_available &&
    !tenant.guarantor_guarantee_policies.where(policy_status: 'active').exists?
end

puts '=' * 90
puts 'GUARANTOR GUARANTEE INTEREST REPORT (agent-wise)'
puts '=' * 90

grand_totals = {
  total_interests: 0,
  eligible: 0,
  by_status: Hash.new(0)
}

TenantConfig.run_for_all do
  agency_name = TenantConfig.cur_tenant[0]

  unless ActiveRecord::Base.connection.table_exists?(:guarantor_guarantee_interests)
    puts "\n#{agency_name}: no guarantor_guarantee_interests table"
    next
  end

  interests = GuarantorGuaranteeInterest
    .includes(tenant: [:reference, :guarantor_guarantee_policies], deal: :managed_by_user)
    .order(:requested_at)

  if interests.empty?
    puts "\n#{agency_name}: 0 interests registered"
    next
  end

  # Group by managing agent on the deal
  by_agent = interests.group_by do |interest|
    agent = interest.deal&.managed_by_user
    agent ? "#{agent.full_name} (id: #{agent.id})" : 'No agent assigned'
  end

  agency_eligible = 0
  agency_by_status = Hash.new(0)

  puts "\n#{'-' * 90}"
  puts "AGENCY: #{agency_name}"
  puts "Total interests: #{interests.size}"
  puts '-' * 90

  by_agent.sort.each do |agent_name, agent_interests|
    eligible_count = agent_interests.count { |i| eligible_to_purchase?(i.tenant) }
    status_counts = agent_interests.group_by(&:status).transform_values(&:size)

    agency_eligible += eligible_count
    status_counts.each { |status, count| agency_by_status[status] += count }

    puts "\n  Agent: #{agent_name}"
    puts "    Total interests:     #{agent_interests.size}"
    puts "    Eligible to buy:     #{eligible_count}"
    puts "    By status:           #{status_counts.sort.to_h}"

    # Optional detail rows
    agent_interests.each do |interest|
      tenant = interest.tenant
      eligible = eligible_to_purchase?(tenant)
      puts "      - interest ##{interest.id} | deal ##{interest.deal_id} | tenant ##{tenant&.id} " \
           "| status: #{interest.status} | eligible: #{eligible ? 'YES' : 'NO'} " \
           "| requested: #{interest.requested_at&.strftime('%Y-%m-%d %H:%M')}"
    end
  end

  puts "\n  AGENCY SUMMARY"
  puts "    Total interests:     #{interests.size}"
  puts "    Eligible to buy:     #{agency_eligible}"
  puts "    By status:           #{agency_by_status.sort.to_h}"

  grand_totals[:total_interests] += interests.size
  grand_totals[:eligible] += agency_eligible
  agency_by_status.each { |status, count| grand_totals[:by_status][status] += count }
end

puts "\n#{'=' * 90}"
puts 'GRAND TOTAL (all agencies)'
puts "  Total interests:   #{grand_totals[:total_interests]}"
puts "  Eligible to buy:   #{grand_totals[:eligible]}"
puts "  By status:         #{grand_totals[:by_status].sort.to_h}"
puts '=' * 90
