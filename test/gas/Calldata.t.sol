// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Base} from "../utils/Base.sol";
import {WotsVectors} from "../wots/QloakWotsVectors.t.sol";
import {QloakWotsFastHarness} from "../wots/QloakWotsFast.t.sol";
import {SlhDsaHarness} from "../slh-dsa/SlhDsaHarness.sol";
import {SlhDsaOpensslVectors} from "../slh-dsa/SlhDsaOpenssl.t.sol";

/// @dev Writes one representative verify call per scheme to snapshots/calldata/<scheme>.hex (the exact calldata a
///      transaction to the harness would carry) and records its execution gas in snapshots/representative.json.
///      script/gas-table.mjs replays these calls on each chain with eth_estimateGas and a state override.
contract CalldataTest is WotsVectors, SlhDsaOpensslVectors {
    QloakWotsFastHarness private wots;

    function setUp() public override {
        wots = new QloakWotsFastHarness();
        h = new SlhDsaHarness();
    }

    function _emit(address target, bytes memory data, string memory name) private {
        (bool ok, bytes memory ret) = target.call(data);
        require(ok && abi.decode(ret, (bool)), string.concat(name, " does not verify"));
        vm.snapshotGasLastCall("representative", name);
        vm.writeFile(string.concat("./snapshots/calldata/", name, ".hex"), vm.toString(data));
    }

    function test_writeRepresentativeCalls() public {
        // Qloak WOTS+: kit signature 2 (an ordinary digest; 0 and 0xff..ff digests are the extremes).
        Case memory c = _kitCase(vm.readFile(KIT), 2);
        _emit(
            address(wots),
            abi.encodeCall(
                QloakWotsFastHarness.verify, (c.sig, c.digest, c.idx, c.path, c.root, c.seed, c.kind, c.epoch)
            ),
            "qloak-wots"
        );
        // SLH-DSA: the first OpenSSL vector of each set (32-byte message, empty context).
        Sig memory s = _load(S, 0);
        _emit(address(h), abi.encodeCall(SlhDsaHarness.verify, (false, s.pk, s.message, s.ctx, s.sig)), "slh-dsa-sha2-128s");
        s = _load(F, 0);
        _emit(address(h), abi.encodeCall(SlhDsaHarness.verify, (true, s.pk, s.message, s.ctx, s.sig)), "slh-dsa-sha2-128f");
    }
}
