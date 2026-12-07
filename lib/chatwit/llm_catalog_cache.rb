# frozen_string_literal: true

# Chatwit: cache policy for the central LLM catalog read by Chatwit::LlmProxy.
#
# An operational catalog is cached for TTL and remembered as the last good one.
# A failed or degraded fetch is cached only for FAILURE_TTL, and the last good
# catalog keeps serving meanwhile. On 07/12/2026 a single HTTP 429 from
# platform-api was cached for five minutes and every Captain editor task
# ("Corrigir gramática e ortografia") failed with 422.
module Chatwit::LlmCatalogCache
  KEY = 'chatwit:witdev_llm_catalog:v2'
  TTL = 5.minutes
  FAILURE_TTL = 30.seconds
  LAST_GOOD_KEY = 'chatwit:witdev_llm_catalog:last_good:v1'
  LAST_GOOD_TTL = 1.day

  def self.fetch(operational_source:)
    Rails.cache.read(KEY) || store(yield, operational_source)
  end

  def self.store(fresh, operational_source)
    operational = fresh['source'] == operational_source
    Rails.cache.write(LAST_GOOD_KEY, fresh, expires_in: LAST_GOOD_TTL) if operational
    served = operational ? fresh : Rails.cache.read(LAST_GOOD_KEY) || fresh
    Rails.logger.warn "[CHATWIT][LLM_PROXY] catalog source=#{fresh['source']}, serving #{served['source']}" unless operational
    Rails.cache.write(KEY, served, expires_in: operational ? TTL : FAILURE_TTL)
    served
  end
  private_class_method :store
end
