import Foundation

public enum SampleData {
    public static let members: [MemberProfile] = [
        MemberProfile(
            id: "member_maria",
            displayName: "Maria Alvarez",
            memberNumber: "HCSC-782-441-009",
            planID: "bluechoice_ppo_750",
            planName: "BlueChoice Premier PPO 750",
            groupNumber: "TX-ACME-2039",
            relationship: "Subscriber",
            effectiveDate: "2026-01-01",
            status: "Active",
            syntheticDOB: "1979-04-18",
            callReason: "Caller asks whether a knee MRI is covered before scheduling."
        ),
        MemberProfile(
            id: "member_jordan",
            displayName: "Jordan Brooks",
            memberNumber: "HCSC-551-220-114",
            planID: "standard_hmo_1400",
            planName: "Standard HMO 1400",
            groupNumber: "IL-RIVER-8110",
            relationship: "Dependent",
            effectiveDate: "2026-02-01",
            status: "Active",
            syntheticDOB: "2011-09-02",
            callReason: "Parent asks about sleep study coverage."
        ),
        MemberProfile(
            id: "member_devon",
            displayName: "Devon Chen",
            memberNumber: "HCSC-944-019-771",
            planID: "bluechoice_ppo_750",
            planName: "BlueChoice Premier PPO 750",
            groupNumber: "TX-ACME-2039",
            relationship: "Spouse",
            effectiveDate: "2026-01-01",
            status: "Active",
            syntheticDOB: "1982-12-11",
            callReason: "Caller asks if a broad genetic panel is excluded."
        )
    ]

    public static let procedures: [Procedure] = [
        Procedure(
            id: "procedure_73721",
            code: "73721",
            codeSystem: "CPT",
            name: "MRI lower extremity joint without contrast",
            category: "Diagnostic imaging",
            commonPhrases: ["knee MRI", "MRI without contrast", "orthopedic MRI"]
        ),
        Procedure(
            id: "procedure_97161",
            code: "97161",
            codeSystem: "CPT",
            name: "Physical therapy evaluation, low complexity",
            category: "Rehabilitation",
            commonPhrases: ["PT evaluation", "physical therapy consult", "rehab evaluation"]
        ),
        Procedure(
            id: "procedure_95810",
            code: "95810",
            codeSystem: "CPT",
            name: "Polysomnography sleep study, age 6 or older",
            category: "Sleep medicine",
            commonPhrases: ["sleep study", "overnight sleep test", "polysomnography"]
        ),
        Procedure(
            id: "procedure_81479",
            code: "81479",
            codeSystem: "CPT",
            name: "Unlisted molecular pathology procedure",
            category: "Genetic testing",
            commonPhrases: ["genetic panel", "molecular test", "unlisted genetics"]
        )
    ]

    public static let coverageRules: [CoverageRule] = [
        CoverageRule(
            id: "rule_ppo_73721",
            planID: "bluechoice_ppo_750",
            procedureCode: "73721",
            status: .conditional,
            summary: "Covered when medically necessary; prior authorization is required for outpatient advanced imaging.",
            memberFacingSummary: "The knee MRI can be covered, but the ordering provider needs prior authorization before the appointment.",
            inclusions: [
                "Outpatient MRI when ordered by an in-network clinician",
                "Evaluation of suspected ligament, meniscus, or occult fracture conditions",
                "Facility and professional components when authorization is approved"
            ],
            exclusions: [
                "Screening MRI without documented symptoms",
                "Repeat imaging without new clinical indication",
                "Out-of-network facility use without plan exception"
            ],
            notes: [
                "Check National Imaging Associates authorization before scheduling.",
                "Deductible and coinsurance may apply after plan allowance.",
                "If the member is already at the facility, advise the provider to request urgent authorization."
            ],
            priorAuthorizationRequired: true,
            sourceDocument: "BlueChoice Premier PPO 750 Evidence of Coverage, Imaging Services, section 4.2",
            lastReviewed: "2026-05-17"
        ),
        CoverageRule(
            id: "rule_ppo_97161",
            planID: "bluechoice_ppo_750",
            procedureCode: "97161",
            status: .covered,
            summary: "Covered for outpatient rehabilitation when medically necessary and billed by an eligible provider.",
            memberFacingSummary: "A low-complexity physical therapy evaluation is covered when it is medically necessary.",
            inclusions: [
                "Initial physical therapy evaluation",
                "In-network outpatient rehabilitation provider",
                "Plan year visit limits tracked after the first visit"
            ],
            exclusions: [
                "Maintenance therapy without restorative goal",
                "Fitness, wellness, or personal training sessions"
            ],
            notes: [
                "No prior authorization is required for the initial evaluation.",
                "Subsequent therapy visits may require utilization review after the plan threshold."
            ],
            priorAuthorizationRequired: false,
            sourceDocument: "BlueChoice Premier PPO 750 Evidence of Coverage, Rehabilitation, section 5.7",
            lastReviewed: "2026-05-17"
        ),
        CoverageRule(
            id: "rule_hmo_95810",
            planID: "standard_hmo_1400",
            procedureCode: "95810",
            status: .conditional,
            summary: "Covered when referred by the primary care physician and authorized before the facility sleep study.",
            memberFacingSummary: "The sleep study can be covered if the primary care doctor submits the referral and the plan approves it first.",
            inclusions: [
                "Facility-based sleep study for suspected sleep apnea",
                "Primary care physician referral",
                "Prior authorization before the service date"
            ],
            exclusions: [
                "Home sleep device purchases",
                "Testing ordered outside the HMO referral path"
            ],
            notes: [
                "HMO referral must be present before authorization review.",
                "Pediatric members may need specialty review depending on diagnosis."
            ],
            priorAuthorizationRequired: true,
            sourceDocument: "Standard HMO 1400 Benefit Booklet, Sleep Medicine, section 6.1",
            lastReviewed: "2026-05-03"
        ),
        CoverageRule(
            id: "rule_ppo_81479",
            planID: "bluechoice_ppo_750",
            procedureCode: "81479",
            status: .excluded,
            summary: "Excluded unless a plan medical policy exception is documented for the specific test and indication.",
            memberFacingSummary: "This broad genetic panel is usually not covered unless a medical policy exception applies.",
            inclusions: [
                "Only specific tests approved through medical policy exception review"
            ],
            exclusions: [
                "Screening panels without diagnosis-specific medical policy support",
                "Tests billed as unlisted molecular pathology without documentation",
                "Direct-to-consumer or non-ordered genetic testing"
            ],
            notes: [
                "Do not give a final denial script if the provider has already submitted documentation.",
                "Offer to review medical policy exception status or route to clinical review."
            ],
            priorAuthorizationRequired: true,
            sourceDocument: "BlueChoice Premier PPO 750 Medical Policy Reference, Molecular Pathology, section 9.4",
            lastReviewed: "2026-05-20"
        )
    ]

    public static func member(id: String) -> MemberProfile? {
        members.first { $0.id == id }
    }

    public static func member(memberNumber: String) -> MemberProfile? {
        let normalized = memberNumber.replacingOccurrences(of: " ", with: "").uppercased()
        return members.first {
            $0.memberNumber.replacingOccurrences(of: " ", with: "").uppercased() == normalized
        }
    }

    public static func procedure(code: String) -> Procedure? {
        procedures.first { $0.code == code }
    }

    public static func procedureSearch(_ query: String) -> [Procedure] {
        let needle = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !needle.isEmpty else { return procedures }

        return procedures.filter { procedure in
            procedure.code.lowercased().contains(needle) ||
            procedure.name.lowercased().contains(needle) ||
            procedure.category.lowercased().contains(needle) ||
            procedure.commonPhrases.contains { $0.lowercased().contains(needle) }
        }
    }

    public static func coverage(planID: String, procedureCode: String) -> CoverageRule? {
        coverageRules.first { $0.planID == planID && $0.procedureCode == procedureCode }
    }
}
