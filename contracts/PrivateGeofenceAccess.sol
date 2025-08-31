// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

/* Zama official library only (no signed encrypted ints) */
import { FHE, ebool, euint64, externalEuint64 } from "@fhevm/solidity/lib/FHE.sol";
/* Network config (Sepolia example) */
import { SepoliaConfig } from "@fhevm/solidity/config/ZamaConfig.sol";

/**
 * @title PrivateGeofenceAccess
 * @notice Encrypted geofence check on uint64 (scaled) coordinates with unsigned shift:
 *         latU = lat + 90*SCALE, lonU = lon + 180*SCALE.
 *         Returns only an ebool (1=in, 0=out).
 */
contract PrivateGeofenceAccess is SepoliaConfig {
    /* ───────── meta ───────── */
    string public constant VERSION = "PrivateGeofenceAccess/1.0.1";

    /* ───────── Ownable ───────── */
    address public owner;
    modifier onlyOwner() { require(msg.sender == owner, "Not owner"); _; }

    /* ───────── Scale & shifts ───────── */
    /// @notice SCALE: units per degree (e.g., 1e6 for microdegrees)
    uint64 public immutable SCALE;
    /// @notice Shifts to map signed domain into uint64 for the input path
    uint64 public immutable SHIFT_LAT; // = 90 * SCALE
    uint64 public immutable SHIFT_LON; // = 180 * SCALE

    /* ───────── Signed bounds (plaintext, scaled) ───────── */
    int64 public latMin; // [-90*SCALE .. +90*SCALE]
    int64 public latMax;
    int64 public lonMin; // [-180*SCALE .. +180*SCALE]
    int64 public lonMax;

    /* ───────── Unsigned-shifted mirrors for euint64 checks ───────── */
    uint64 public latMinU;
    uint64 public latMaxU;
    uint64 public lonMinU;
    uint64 public lonMaxU;

    /* ───────── Events ───────── */
    event GeofenceUpdated(int64 latMin, int64 latMax, int64 lonMin, int64 lonMax, uint64 scale);
    event AccessChecked(address indexed user, bytes32 resultHandle); // ebool handle

    /* ───────── Ctor ───────── */
    constructor(
        uint64 scale,
        int64 _latMin,
        int64 _latMax,
        int64 _lonMin,
        int64 _lonMax
    ) {
        owner = msg.sender;
        require(scale > 0, "scale=0");
        SCALE = scale;

        // ✅ чистые uint64 без знаковых кастов
        SHIFT_LAT = scale * 90;
        SHIFT_LON = scale * 180;

        _setGeofence(_latMin, _latMax, _lonMax, _lonMax); // temp to silence warnings; will be set below
        _setGeofence(_latMin, _latMax, _lonMin, _lonMax);
    }

    /* ───────── Admin ───────── */
    function transferOwnership(address newOwner) external onlyOwner {
        require(newOwner != address(0), "zero owner");
        owner = newOwner;
    }

    /// @notice Update rectangle in signed scaled degrees.
    function setGeofence(
        int64 _latMin,
        int64 _latMax,
        int64 _lonMin,
        int64 _lonMax
    ) external onlyOwner {
        _setGeofence(_latMin, _latMax, _lonMin, _lonMax);
    }

    /* ───────── Main (unsigned path only) ───────── */
    /**
     * @notice Check access using encrypted unsigned coords (euint64), shifted into [0..] domain.
     *         Caller must pre-shift before encryption:
     *            latU = lat + 90*SCALE
     *            lonU = lon + 180*SCALE
     */
    function checkAccess(
        externalEuint64 latExtU,
        externalEuint64 lonExtU,
        bytes calldata proof
    ) external returns (ebool access) {
        require(proof.length > 0, "empty proof");

        // Deserialize encrypted inputs
        euint64 latU = FHE.fromExternal(latExtU, proof);
        euint64 lonU = FHE.fromExternal(lonExtU, proof);

        // latMinU <= latU <= latMaxU
        ebool latLo = FHE.ge(latU, FHE.asEuint64(latMinU));
        ebool latHi = FHE.le(latU, FHE.asEuint64(latMaxU));
        ebool latOk = FHE.and(latLo, latHi);

        // lonMinU <= lonU <= lonMaxU
        ebool lonLo = FHE.ge(lonU, FHE.asEuint64(lonMinU));
        ebool lonHi = FHE.le(lonU, FHE.asEuint64(lonMaxU));
        ebool lonOk = FHE.and(lonLo, lonHi);

        access = FHE.and(latOk, lonOk);

        // ACL: caller can decrypt; also make globally decryptable if you want public UI
        FHE.allow(access, msg.sender);
        FHE.makePubliclyDecryptable(access);

        emit AccessChecked(msg.sender, FHE.toBytes32(access));
        return access;
    }

    /* ───────── Views (no FHE ops) ───────── */

    function getSignedBounds()
        external
        view
        returns (int64, int64, int64, int64, uint64)
    {
        return (latMin, latMax, lonMin, lonMax, SCALE);
    }

    function getUnsignedShiftedBounds()
        external
        view
        returns (uint64, uint64, uint64, uint64, uint64, uint64)
    {
        return (latMinU, latMaxU, lonMinU, lonMaxU, SHIFT_LAT, SHIFT_LON);
    }

    /* ───────── Internal ───────── */

    function _setGeofence(
        int64 _latMin,
        int64 _latMax,
        int64 _lonMin,
        int64 _lonMax
    ) internal {
        require(_latMin <= _latMax, "latMin>latMax");
        require(_lonMin <= _lonMax, "lonMin>lonMax");

        // Bounds in signed space, derived from SCALE (avoid int<->uint zig-zag)
        int64 latBound = int64(int256(uint256(SCALE)) * 90);
        int64 lonBound = int64(int256(uint256(SCALE)) * 180);

        require(_latMin >= -latBound && _latMax <= latBound, "lat out of range");
        require(_lonMin >= -lonBound && _lonMax <= lonBound, "lon out of range");

        latMin = _latMin; latMax = _latMax;
        lonMin = _lonMin; lonMax = _lonMax;

        // Precompute unsigned-shifted mirrors for euint64 path
        latMinU = _toUnsignedShifted(_latMin, SHIFT_LAT);
        latMaxU = _toUnsignedShifted(_latMax, SHIFT_LAT);
        lonMinU = _toUnsignedShifted(_lonMin, SHIFT_LON);
        lonMaxU = _toUnsignedShifted(_lonMax, SHIFT_LON);

        emit GeofenceUpdated(_latMin, _latMax, _lonMin, _lonMax, SCALE);
    }

    function _toUnsignedShifted(int64 v, uint64 shift)
        internal
        pure
        returns (uint64 u)
    {
        // v ∈ [-shift .. +shift] (by construction), so v + shift ∈ [0 .. 2*shift]
        int256 sum = int256(v) + int256(uint256(shift));
        require(sum >= 0 && uint256(sum) <= type(uint64).max, "shift overflow");
        u = uint64(uint256(sum));
    }
}
