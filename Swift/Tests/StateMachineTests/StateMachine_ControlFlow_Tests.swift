//
//  Copyright © 2026 PassiveLogic, Inc. All rights reserved.
//

import Nimble
@testable import StateMachine
import XCTest

/// Exercises the control-flow support (`for`, `if`, `if`/`else`) in
/// `DefinitionBuilder` and `EventHandlerArrayBuilder`, which allows states and
/// event handlers to be produced from runtime data instead of a fixed-arity
/// literal block.
final class StateMachine_ControlFlow_Tests: XCTestCase, StateMachineBuilder {

    enum State: Hashable {

        case step0, step1, step2, step3, maintenance
    }

    enum Event: Hashable {

        case advance, reset, service
    }

    enum SideEffect: Equatable {

        case reachedEnd
    }

    typealias ChainStateMachine = StateMachine<State, Event, SideEffect>
    typealias ValidTransition = ChainStateMachine.Transition.Valid

    /// Builds a linear chain over `steps` with a `for` loop, an optional
    /// maintenance state behind `if`, and per-state handlers chosen with
    /// `if`/`else` inside the `state { ... }` block.
    static func chainStateMachine(
        steps: [State],
        includeMaintenance: Bool
    ) -> ChainStateMachine {
        ChainStateMachine {
            initialState(steps[0])
            for (index, step) in steps.enumerated() {
                state(step) {
                    if index + 1 < steps.count {
                        on(.advance) {
                            transition(to: steps[index + 1])
                        }
                    } else {
                        on(.advance) {
                            dontTransition(emit: .reachedEnd)
                        }
                    }
                    if includeMaintenance {
                        on(.service) {
                            transition(to: .maintenance)
                        }
                    }
                    on(.reset) {
                        transition(to: steps[0])
                    }
                }
            }
            if includeMaintenance {
                state(.maintenance) {
                    on(.reset) {
                        transition(to: steps[0])
                    }
                }
            }
        }
    }

    func testForLoopStatesAreAllReachable() throws {
        let steps: [State] = [.step0, .step1, .step2, .step3]
        let stateMachine: ChainStateMachine = Self.chainStateMachine(steps: steps, includeMaintenance: false)
        for expected in steps.dropFirst() {
            let transition: ValidTransition = try stateMachine.transition(.advance)
            expect(transition.toState) == expected
        }
        expect(stateMachine.state) == .step3
    }

    func testLastLoopStateKeepsItsOwnHandlers() throws {
        let steps: [State] = [.step0, .step1]
        let stateMachine: ChainStateMachine = Self.chainStateMachine(steps: steps, includeMaintenance: false)
        try stateMachine.transition(.advance)
        let transition: ValidTransition = try stateMachine.transition(.advance)
        expect(transition.toState) == .step1
        expect(transition.sideEffect) == .reachedEnd
    }

    func testOptionalStateIsIncludedWhenConditionHolds() throws {
        let stateMachine: ChainStateMachine = Self.chainStateMachine(
            steps: [.step0, .step1],
            includeMaintenance: true
        )
        try stateMachine.transition(.service)
        expect(stateMachine.state) == .maintenance
        let transition: ValidTransition = try stateMachine.transition(.reset)
        expect(transition.toState) == .step0
    }

    func testOptionalStateIsOmittedWhenConditionFails() throws {
        let stateMachine: ChainStateMachine = Self.chainStateMachine(
            steps: [.step0, .step1],
            includeMaintenance: false
        )
        expect(try stateMachine.transition(.service))
            .to(throwError(ChainStateMachine.Transition.Invalid()))
    }
}

extension StateMachine_ControlFlow_Tests.State: StateMachineHashable {}

extension StateMachine_ControlFlow_Tests.Event: StateMachineHashable {}
