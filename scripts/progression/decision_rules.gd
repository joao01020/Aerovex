extends RefCounted
## Initial gameplay balance. All values are fictional and adjustable.
## An offer is not a completed service; the outcome determines its reward.

const VERSION := 1
const AXES := {
    "professional_reputation": 0,
    "criminal_influence": 0,
    "criminal_exposure": 0,
    "criminal_dependency": 0,
    "social_responsibility": 0,
    "rivalry": 0,
    "psychological_pressure": 0,
}

const ACTIONS := {
    "unauthorized_access": {"axes": {"criminal_exposure": 3}, "trust": 0, "outcomes": []},
    "offer_assistance": {"axes": {}, "trust": 0, "outcomes": ["accepted", "refused", "angry", "reported"]},
    "ignore": {"axes": {}, "trust": 0, "outcomes": [], "events": [{"kind": "case_followup", "delay": 2880}]},
    "sell": {"axes": {"criminal_exposure": 5, "psychological_pressure": 2}, "trust": 0, "outcomes": ["sold", "refused", "reported"]},
    "blackmail": {"axes": {"criminal_exposure": 12, "psychological_pressure": 8, "rivalry": 5}, "trust": -12, "outcomes": ["paid", "refused", "reported"]},
    "authorized_service": {"axes": {}, "trust": 0, "outcomes": ["completed", "failed"]},
}

const OUTCOMES := {
    "offer_assistance:accepted": {"axes": {}, "trust": 5},
    "offer_assistance:refused": {"axes": {}, "trust": 0},
    "offer_assistance:angry": {"axes": {"rivalry": 2}, "trust": -5, "events": [{"kind": "resident_reaction", "delay": 60}]},
    "offer_assistance:reported": {"axes": {"rivalry": 3}, "trust": -8, "events": [{"kind": "complaint_review", "delay": 180}]},
    "authorized_service:completed": {"axes": {"professional_reputation": 6, "social_responsibility": 2}, "trust": 8, "events": [{"kind": "referral_candidate", "delay": 1440}]},
    "authorized_service:failed": {"axes": {"professional_reputation": -2}, "trust": -3},
    "sell:sold": {"axes": {"criminal_influence": 9, "criminal_dependency": 4, "criminal_exposure": 3}, "trust": 0, "events": [{"kind": "market_followup", "delay": 720}, {"kind": "exposure_review", "delay": 1440}]},
    "sell:refused": {"axes": {}, "trust": 0},
    "sell:reported": {"axes": {"criminal_exposure": 8, "rivalry": 3}, "trust": 0, "events": [{"kind": "complaint_review", "delay": 180}]},
    "blackmail:paid": {"axes": {"criminal_influence": 7, "criminal_dependency": 9, "criminal_exposure": 8, "psychological_pressure": 5, "rivalry": 5}, "trust": -5, "events": [{"kind": "resident_reaction", "delay": 360}, {"kind": "exposure_review", "delay": 720}]},
    "blackmail:refused": {"axes": {"rivalry": 4, "psychological_pressure": 2}, "trust": -3, "events": [{"kind": "resident_reaction", "delay": 180}]},
    "blackmail:reported": {"axes": {"criminal_exposure": 15, "rivalry": 6, "psychological_pressure": 4}, "trust": -5, "events": [{"kind": "complaint_review", "delay": 180}, {"kind": "exposure_review", "delay": 360}]},
}

static func action_rule(action: String) -> Dictionary:
    return ACTIONS.get(action, {})

static func outcome_rule(action: String, outcome: String) -> Dictionary:
    return OUTCOMES.get(action + ":" + outcome, {})
