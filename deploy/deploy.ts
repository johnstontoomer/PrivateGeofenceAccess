// deploy/deploy.ts
import { DeployFunction } from "hardhat-deploy/types";
import { HardhatRuntimeEnvironment } from "hardhat/types";

const func: DeployFunction = async (hre: HardhatRuntimeEnvironment) => {
  const { deployments, getNamedAccounts } = hre;
  const { deploy, log, read } = deployments;
  const { deployer } = await getNamedAccounts();

  // ─── ENV ──────────────────────────────────────────────
  // Пример .env ниже
  const SCALE_STR = process.env.GEOFENCE_SCALE ?? "1000000"; // 1e6 = microdegrees
  const LAT_MIN_DEG = process.env.GEOFENCE_LAT_MIN_DEG ?? "51.48";
  const LAT_MAX_DEG = process.env.GEOFENCE_LAT_MAX_DEG ?? "51.54";
  const LON_MIN_DEG = process.env.GEOFENCE_LON_MIN_DEG ?? "-0.20";
  const LON_MAX_DEG = process.env.GEOFENCE_LON_MAX_DEG ?? "0.05";

  const scale = BigInt(SCALE_STR);

  // Безопасный helper для конвертации градусов -> int64 в выбранном скейле
  const toScaled = (degStr: string, scaleBI: bigint): bigint => {
    const deg = Number(degStr);
    if (!Number.isFinite(deg)) throw new Error(`Bad degree: ${degStr}`);
    // Для scale до ~1e9 и |deg|<=180 — укладываемся в безопасный double
    const scaledNum = Math.round(deg * Number(scaleBI));
    return BigInt(scaledNum);
  };

  const latMin = toScaled(LAT_MIN_DEG, scale);
  const latMax = toScaled(LAT_MAX_DEG, scale);
  const lonMin = toScaled(LON_MIN_DEG, scale);
  const lonMax = toScaled(LON_MAX_DEG, scale);

  if (latMin > latMax) throw new Error("latMin > latMax");
  if (lonMin > lonMax) throw new Error("lonMin > lonMax");

  // Диапазоны проверки (как в контракте)
  const LAT_BOUND = 90n * scale;
  const LON_BOUND = 180n * scale;
  if (latMin < -LAT_BOUND || latMax > LAT_BOUND) throw new Error("lat out of range");
  if (lonMin < -LON_BOUND || lonMax > LON_BOUND) throw new Error("lon out of range");

  log(`Deploy with args:
  scale=${scale}
  latMin=${latMin}  latMax=${latMax}
  lonMin=${lonMin}  lonMax=${lonMax}
  `);

  const res = await deploy("PrivateGeofenceAccess", {
    from: deployer,
    contract: "contracts/PrivateGeofenceAccess.sol:PrivateGeofenceAccess",
    args: [scale.toString(), latMin.toString(), latMax.toString(), lonMin.toString(), lonMax.toString()],
    log: true,
  });

  log(`✅ PrivateGeofenceAccess deployed at: ${res.address}`);

  // Проверочные чтения
  try {
    const version: string = await read("PrivateGeofenceAccess", "VERSION"); // public constant
    const signed = await read("PrivateGeofenceAccess", "getSignedBounds");
    const shifted = await read("PrivateGeofenceAccess", "getUnsignedShiftedBounds");
    log(`ℹ️ VERSION(): ${version}`);
    log(`ℹ️ Signed bounds: ${JSON.stringify(signed)}`);
    log(`ℹ️ Unsigned+shifted bounds: ${JSON.stringify(shifted)}`);
  } catch (e) {
    log(`(warn) post-deploy read failed: ${(e as Error).message}`);
  }
};

export default func;
func.id = "deploy_PrivateGeofenceAccess";
func.tags = ["PrivateGeofenceAccess"];
