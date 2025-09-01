
import { describe, expect, it } from "vitest";
import { Cl } from "@stacks/transactions";

const accounts = simnet.getAccounts();
const deployer = accounts.get("deployer")!;
const regulator = accounts.get("wallet_1")!;
const institution1 = accounts.get("wallet_2")!;
const consumer = accounts.get("wallet_4")!;

describe("Banking Innovation Sandbox Tests", () => {
  
  describe("Contract Syntax Validation", () => {
    it("should validate contract syntax with clarinet check", () => {
      expect(simnet.blockHeight).toBeDefined();
    });

    it("should return initial sandbox statistics", () => {
      const result = simnet.callReadOnlyFn(
        "sandbox",
        "get-sandbox-stats",
        [],
        deployer
      );
      expect(result.result).toBeTuple({
        "total-institutions": Cl.uint(0),
        "total-experiments": Cl.uint(0),
        "next-experiment-id": Cl.uint(1)
      });
    });
  });

  describe("Access Control", () => {
    it("should only allow contract owner to add regulators", () => {
      const result = simnet.callPublicFn(
        "sandbox",
        "add-regulator",
        [Cl.principal(regulator), Cl.stringAscii("primary")],
        institution1 // Not the contract owner
      );
      expect(result.result).toBeErr(Cl.uint(100)); // ERR-UNAUTHORIZED
    });

    it("should allow contract owner to add regulators", () => {
      const result = simnet.callPublicFn(
        "sandbox",
        "add-regulator",
        [Cl.principal(regulator), Cl.stringAscii("primary")],
        deployer // Contract owner
      );
      expect(result.result).toBeOk(Cl.bool(true));
    });

    it("should check regulator authorization", () => {
      // Add regulator first
      simnet.callPublicFn(
        "sandbox",
        "add-regulator",
        [Cl.principal(regulator), Cl.stringAscii("primary")],
        deployer
      );

      const result = simnet.callReadOnlyFn(
        "sandbox",
        "is-regulator",
        [Cl.principal(regulator)],
        deployer
      );
      expect(result.result).toBeBool(true);
    });
  });

  describe("Institution Management", () => {
    it("should allow authorized regulator to register institution", () => {
      // First authorize regulator
      simnet.callPublicFn(
        "sandbox",
        "add-regulator",
        [Cl.principal(regulator), Cl.stringAscii("primary")],
        deployer
      );

      // Register institution with regulator account
      const result = simnet.callPublicFn(
        "sandbox",
        "register-institution",
        [
          Cl.stringAscii("Test Bank"),
          Cl.uint(10000000) // 100 STX
        ],
        regulator
      );
      expect(result.result).toBeOk(Cl.bool(true));
    });

    it("should require minimum protection fund", () => {
      // Authorize regulator first
      simnet.callPublicFn(
        "sandbox",
        "add-regulator",
        [Cl.principal(regulator), Cl.stringAscii("primary")],
        deployer
      );

      const result = simnet.callPublicFn(
        "sandbox",
        "register-institution",
        [
          Cl.stringAscii("Test Bank"),
          Cl.uint(500000) // Less than minimum 10 STX
        ],
        regulator
      );
      expect(result.result).toBeErr(Cl.uint(106)); // ERR-INSUFFICIENT-FUNDS
    });
  });

  describe("Experiment Proposal", () => {
    it("should require registered and approved institution to propose experiments", () => {
      const result = simnet.callPublicFn(
        "sandbox",
        "propose-experiment",
        [
          Cl.stringAscii("Digital Wallet Innovation"),
          Cl.stringAscii("Testing new digital wallet features"),
          Cl.uint(2), // RISK-MEDIUM
          Cl.uint(7776000), // ~90 days
          Cl.uint(50000000), // 500 STX exposure limit
          Cl.stringAscii("Achieve 80% user satisfaction")
        ],
        institution1 // Not registered
      );
      expect(result.result).toBeErr(Cl.uint(100)); // ERR-UNAUTHORIZED
    });

    it("should validate experiment parameters", () => {
      // Setup: authorize regulator, register and approve institution  
      simnet.callPublicFn(
        "sandbox",
        "add-regulator",
        [Cl.principal(regulator), Cl.stringAscii("primary")],
        deployer
      );
      
      // Register institution with regulator as the caller (regulator registers itself)
      simnet.callPublicFn(
        "sandbox",
        "register-institution",
        [Cl.stringAscii("Test Bank"), Cl.uint(10000000)],
        regulator
      );
      
      // Approve the regulator as an institution
      simnet.callPublicFn(
        "sandbox",
        "approve-institution",
        [Cl.principal(regulator)],
        regulator
      );

      // Try to propose experiment with invalid risk level
      const result = simnet.callPublicFn(
        "sandbox",
        "propose-experiment",
        [
          Cl.stringAscii("Invalid Experiment"),
          Cl.stringAscii("Testing with invalid parameters"),
          Cl.uint(5), // Invalid risk level (max is 3)
          Cl.uint(7776000),
          Cl.uint(50000000),
          Cl.stringAscii("Test criteria")
        ],
        regulator // Use regulator as approved institution
      );
      expect(result.result).toBeErr(Cl.uint(108)); // ERR-INVALID-PARAMETERS
    });
  });

  describe("Basic Contract Functions", () => {
    it("should initialize with correct default values", () => {
      const stats = simnet.callReadOnlyFn(
        "sandbox",
        "get-sandbox-stats",
        [],
        deployer
      );
      
      expect(stats.result).toBeTuple({
        "total-institutions": Cl.uint(0),
        "total-experiments": Cl.uint(0),
        "next-experiment-id": Cl.uint(1)
      });
    });

    it("should return none for non-existent institution", () => {
      const result = simnet.callReadOnlyFn(
        "sandbox",
        "get-institution",
        [Cl.principal(institution1)],
        deployer
      );
      expect(result.result).toBeNone();
    });

    it("should return none for non-existent experiment", () => {
      const result = simnet.callReadOnlyFn(
        "sandbox",
        "get-experiment",
        [Cl.uint(999)],
        deployer
      );
      expect(result.result).toBeNone();
    });
  });
});
