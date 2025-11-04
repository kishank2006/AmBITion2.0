const hre = require("hardhat");

async function main() {
  const [deployer] = await hre.ethers.getSigners();

  console.log("Deploying DeFi Aggregator contract with account:", deployer.address);

  const DeFiAggregator = await hre.ethers.getContractFactory("DeFiAggregator");
  const deFiAggregator = await DeFiAggregator.deploy();

  await deFiAggregator.deployed();

  console.log("DeFi Aggregator deployed to:", deFiAggregator.address);
}

main()
  .then(() => process.exit(0))
  .catch(error => {
    console.error(error);
    process.exit(1);
  });
