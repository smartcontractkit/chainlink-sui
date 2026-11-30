#[test_only]
module mcms::mcms_deployer_test;

use mcms::mcms_account;
use mcms::mcms_deployer::{Self, DeployerState};
use mcms::mcms_registry::{Self, Registry};
use sui::package::{Self, UpgradeCap};
use sui::test_scenario::{Self as ts, Scenario};

public struct MCMS_DEPLOYER_TEST has drop {}

public struct TestOwnerCap has key, store {
    id: UID,
}

const OTHER_PACKAGE: address = @0xBBBB;

fun create_test_scenario(): Scenario {
    ts::begin(@0xA)
}

fun generate_upgrade_cap(ctx: &mut TxContext): UpgradeCap {
    package::test_publish(mcms_registry::get_multisig_address().to_id(), ctx)
}

#[test]
fun test_register_upgrade_cap() {
    let mut scenario = create_test_scenario();

    {
        let ctx = ts::ctx(&mut scenario);
        mcms_registry::test_init(ctx);
        mcms_deployer::test_init(ctx);
        mcms_account::test_init(ctx);
    };

    {
        ts::next_tx(&mut scenario, @0xB);
        let mut deployer_state = ts::take_shared<DeployerState>(&scenario);
        let mut registry = ts::take_shared<Registry>(&scenario);

        let upgrade_cap = generate_upgrade_cap(ts::ctx(&mut scenario));

        ts::next_tx(&mut scenario, @0xA);
        let ctx = ts::ctx(&mut scenario);
        let publisher = package::test_claim(MCMS_DEPLOYER_TEST {}, ctx);

        let publisher_wrapper = mcms_registry::create_publisher_wrapper(
            &publisher,
            MCMS_DEPLOYER_TEST {},
        );

        // First register with MCMS registry
        mcms_registry::register_entrypoint<MCMS_DEPLOYER_TEST, TestOwnerCap>(
            &mut registry,
            publisher_wrapper,
            MCMS_DEPLOYER_TEST {},
            TestOwnerCap { id: object::new(ctx) },
            vector[b"mcms_deployer_test"], // Allowed test module
            ctx,
        );

        // Then register with MCMS deployer
        mcms_deployer::register_upgrade_cap(
            &mut deployer_state,
            &registry,
            upgrade_cap,
            ctx,
        );

        transfer::public_transfer(publisher, @0xA);
        ts::return_shared(deployer_state);
        ts::return_shared(registry);
    };

    ts::end(scenario);
}

#[test]
#[expected_failure(abort_code = mcms::mcms_deployer::EPackageAddressNotRegistered)]
fun test_register_upgrade_cap_without_existing_package_fails() {
    let mut scenario = create_test_scenario();

    {
        let ctx = ts::ctx(&mut scenario);
        mcms_registry::test_init(ctx);
        mcms_deployer::test_init(ctx);
    };

    {
        ts::next_tx(&mut scenario, @0xB);
        let mut deployer_state = ts::take_shared<DeployerState>(&scenario);
        let registry = ts::take_shared<Registry>(&scenario);
        let ctx = ts::ctx(&mut scenario);

        let upgrade_cap = generate_upgrade_cap(ctx);

        // This should fail because the package address is not registered
        mcms_deployer::register_upgrade_cap(
            &mut deployer_state,
            &registry,
            upgrade_cap,
            ctx,
        );

        ts::return_shared(deployer_state);
        ts::return_shared(registry);
    };

    ts::end(scenario);
}

#[test]
#[expected_failure(abort_code = mcms::mcms_deployer::EUpgradeCapNotOwnedByProof)]
fun test_release_upgrade_cap_current_other_package_fails() {
    let mut scenario = create_test_scenario();

    {
        let ctx = ts::ctx(&mut scenario);
        mcms_registry::test_init(ctx);
        mcms_deployer::test_init(ctx);
    };

    {
        ts::next_tx(&mut scenario, @0xA);
        let mut deployer_state = ts::take_shared<DeployerState>(&scenario);
        let mut registry = ts::take_shared<Registry>(&scenario);
        let ctx = ts::ctx(&mut scenario);

        let publisher = package::test_claim(MCMS_DEPLOYER_TEST {}, ctx);
        let publisher_wrapper = mcms_registry::create_publisher_wrapper(
            &publisher,
            MCMS_DEPLOYER_TEST {},
        );
        mcms_registry::register_entrypoint<MCMS_DEPLOYER_TEST, TestOwnerCap>(
            &mut registry,
            publisher_wrapper,
            MCMS_DEPLOYER_TEST {},
            TestOwnerCap { id: object::new(ctx) },
            vector[b"mcms_deployer_test"],
            ctx,
        );

        let other_cap = package::test_publish(OTHER_PACKAGE.to_id(), ctx);
        mcms_deployer::test_register_upgrade_cap_with_original(
            &mut deployer_state,
            other_cap,
            OTHER_PACKAGE,
        );

        let upgrade_cap = mcms_deployer::release_upgrade_cap_current(
            &mut deployer_state,
            &registry,
            OTHER_PACKAGE,
            MCMS_DEPLOYER_TEST {},
        );

        transfer::public_transfer(upgrade_cap, @0xA);
        transfer::public_transfer(publisher, @0xA);
        ts::return_shared(deployer_state);
        ts::return_shared(registry);
    };

    ts::end(scenario);
}

#[test]
fun test_release_upgrade_cap_then_register_again() {
    let mut scenario = create_test_scenario();

    {
        let ctx = ts::ctx(&mut scenario);
        mcms_registry::test_init(ctx);
        mcms_deployer::test_init(ctx);
    };

    {
        ts::next_tx(&mut scenario, @0xA);
        let mut deployer_state = ts::take_shared<DeployerState>(&scenario);
        let mut registry = ts::take_shared<Registry>(&scenario);
        let ctx = ts::ctx(&mut scenario);

        let publisher = package::test_claim(MCMS_DEPLOYER_TEST {}, ctx);
        let publisher_wrapper = mcms_registry::create_publisher_wrapper(
            &publisher,
            MCMS_DEPLOYER_TEST {},
        );
        mcms_registry::register_entrypoint<MCMS_DEPLOYER_TEST, TestOwnerCap>(
            &mut registry,
            publisher_wrapper,
            MCMS_DEPLOYER_TEST {},
            TestOwnerCap { id: object::new(ctx) },
            vector[b"mcms_deployer_test"],
            ctx,
        );

        let upgrade_cap = generate_upgrade_cap(ctx);
        mcms_deployer::register_upgrade_cap(&mut deployer_state, &registry, upgrade_cap, ctx);

        let upgrade_cap = mcms_deployer::release_upgrade_cap(
            &mut deployer_state,
            &registry,
            MCMS_DEPLOYER_TEST {},
        );
        mcms_deployer::register_upgrade_cap(&mut deployer_state, &registry, upgrade_cap, ctx);

        assert!(
            mcms_deployer::has_upgrade_cap(&deployer_state, mcms_registry::get_multisig_address()),
        );

        transfer::public_transfer(publisher, @0xA);
        ts::return_shared(deployer_state);
        ts::return_shared(registry);
    };

    ts::end(scenario);
}

#[test]
#[expected_failure(abort_code = mcms::mcms_deployer::EUpgradeCapAlreadyBound)]
fun test_bind_upgrade_cap_original_already_bound_fails() {
    let mut scenario = create_test_scenario();

    {
        let ctx = ts::ctx(&mut scenario);
        mcms_registry::test_init(ctx);
        mcms_deployer::test_init(ctx);
        mcms_account::test_init(ctx);
    };

    {
        ts::next_tx(&mut scenario, @0xA);
        let mut deployer_state = ts::take_shared<DeployerState>(&scenario);
        let mut registry = ts::take_shared<Registry>(&scenario);
        let owner_cap = ts::take_from_sender<mcms_account::OwnerCap>(&scenario);
        let ctx = ts::ctx(&mut scenario);

        let publisher = package::test_claim(MCMS_DEPLOYER_TEST {}, ctx);
        let publisher_wrapper = mcms_registry::create_publisher_wrapper(
            &publisher,
            MCMS_DEPLOYER_TEST {},
        );
        mcms_registry::register_entrypoint<MCMS_DEPLOYER_TEST, TestOwnerCap>(
            &mut registry,
            publisher_wrapper,
            MCMS_DEPLOYER_TEST {},
            TestOwnerCap { id: object::new(ctx) },
            vector[b"mcms_deployer_test"],
            ctx,
        );

        let other_cap = package::test_publish(OTHER_PACKAGE.to_id(), ctx);
        mcms_deployer::test_register_upgrade_cap_with_original(
            &mut deployer_state,
            other_cap,
            mcms_registry::get_multisig_address(),
        );

        mcms_deployer::bind_upgrade_cap_original(
            &owner_cap,
            &mut deployer_state,
            &registry,
            OTHER_PACKAGE,
            mcms_registry::get_multisig_address(),
        );

        transfer::public_transfer(publisher, @0xA);
        ts::return_to_sender(&scenario, owner_cap);
        ts::return_shared(deployer_state);
        ts::return_shared(registry);
    };

    ts::end(scenario);
}

#[test]
#[expected_failure(abort_code = mcms::mcms_deployer::EPackageAddressNotRegistered)]
fun test_bind_upgrade_cap_original_without_cap_fails() {
    let mut scenario = create_test_scenario();

    {
        let ctx = ts::ctx(&mut scenario);
        mcms_registry::test_init(ctx);
        mcms_deployer::test_init(ctx);
        mcms_account::test_init(ctx);
    };

    {
        ts::next_tx(&mut scenario, @0xA);
        let mut deployer_state = ts::take_shared<DeployerState>(&scenario);
        let mut registry = ts::take_shared<Registry>(&scenario);
        let owner_cap = ts::take_from_sender<mcms_account::OwnerCap>(&scenario);
        let ctx = ts::ctx(&mut scenario);

        let publisher = package::test_claim(MCMS_DEPLOYER_TEST {}, ctx);
        let publisher_wrapper = mcms_registry::create_publisher_wrapper(
            &publisher,
            MCMS_DEPLOYER_TEST {},
        );
        mcms_registry::register_entrypoint<MCMS_DEPLOYER_TEST, TestOwnerCap>(
            &mut registry,
            publisher_wrapper,
            MCMS_DEPLOYER_TEST {},
            TestOwnerCap { id: object::new(ctx) },
            vector[b"mcms_deployer_test"],
            ctx,
        );

        mcms_deployer::bind_upgrade_cap_original(
            &owner_cap,
            &mut deployer_state,
            &registry,
            @0xDEAD,
            mcms_registry::get_multisig_address(),
        );

        transfer::public_transfer(publisher, @0xA);
        ts::return_to_sender(&scenario, owner_cap);
        ts::return_shared(deployer_state);
        ts::return_shared(registry);
    };

    ts::end(scenario);
}

#[test]
#[expected_failure(abort_code = mcms::mcms_deployer::EPackageAddressNotRegistered)]
fun test_bind_upgrade_cap_original_unregistered_original_fails() {
    let mut scenario = create_test_scenario();

    {
        let ctx = ts::ctx(&mut scenario);
        mcms_registry::test_init(ctx);
        mcms_deployer::test_init(ctx);
        mcms_account::test_init(ctx);
    };

    {
        ts::next_tx(&mut scenario, @0xA);
        let mut deployer_state = ts::take_shared<DeployerState>(&scenario);
        let registry = ts::take_shared<Registry>(&scenario);
        let owner_cap = ts::take_from_sender<mcms_account::OwnerCap>(&scenario);
        let ctx = ts::ctx(&mut scenario);

        let legacy_cap = package::test_publish(OTHER_PACKAGE.to_id(), ctx);
        mcms_deployer::test_register_upgrade_cap_without_original(&mut deployer_state, legacy_cap);

        mcms_deployer::bind_upgrade_cap_original(
            &owner_cap,
            &mut deployer_state,
            &registry,
            OTHER_PACKAGE,
            @0xDEAD,
        );

        ts::return_to_sender(&scenario, owner_cap);
        ts::return_shared(deployer_state);
        ts::return_shared(registry);
    };

    ts::end(scenario);
}
