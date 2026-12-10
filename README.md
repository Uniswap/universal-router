# Universal Router

Please read the [Contributions](https://github.com/Uniswap/universal-router#contributions) section before submitting a Pull Request.

To see the commit of the smart contracts that was used in the latest deployment, see branch `deployed-commit`. To see the addresses of this latest deployment on each network, see folder `deploy-addresses`.

## High-Level Overview

The Universal Router is a ERC20 and NFT swap router that allows users greater flexibility when performing trades across multiple token types.

Our flexible command style allows us to provide users with:

- Splitting and interleaving of Uniswap trades
- Purchases of NFTs across 8 marketplaces
- Partial fills of trades
- Wrapping and Unwrapping of ETH
- Time-bound, signature controlled token approvals using [Permit2](https://github.com/Uniswap/permit2)

Transactions are encoded using a string of commands, allowing users to have maximum flexibility over what they want to perform. With all of these features available in a single transaction, the possibilities available to users are endless

## Contract Overview

The Universal Router codebase consists of the `UniversalRouter` contract, and all of its dependencies. The purpose of the `UniversalRouter` is to allow users to unify Uniswap ERC20 swaps (on V2 and V3) with NFT purchases across 8 marketplaces, in a single transaction.

`UniversalRouter` integrates with [Permit2](https://github.com/Uniswap/permit2), to enable users to have more safety, flexibility, and control over their ERC20 token approvals.

### UniversalRouter command encoding

Calls to `UniversalRouter.execute`, the entrypoint to the contracts, provide 2 main parameters:

- `bytes commands`: A bytes string. Each individual byte represents 1 command that the transaction will execute.
- `bytes[] inputs`: An array of bytes strings. Each element in the array is the encoded parameters for a command.

`commands[i]` is the command that will use `inputs[i]` as its encoded input parameters.

Through function overloading there is also an optional third parameter for the `execute` function:

- `uint256 deadline`: The timestamp deadline by which this transaction must be executed. Transactions executed after this specified deadline will revert.

#### How the command byte is structured

Each command is a `bytes1` containing the following 8 bits:

```
 0 1 2 3 4 5 6 7
┌─┬─┬───────────┐
│f│r|  command  │
└─┴─┴───────────┘
```

- `f` is a single bit flag, that signals whether or not the command should be allowed to revert. If `f` is `false`, and the command reverts, then the entire transaction will revert. If `f` is `true` and the command reverts then the transaction will continue, allowing us to achieve partial fills. The flag only has an effect on commands built on an external call: `PERMIT2_PERMIT`, `PERMIT2_PERMIT_BATCH`, `BALANCE_CHECK_ERC20`, `V3_POSITION_MANAGER_PERMIT`, `V3_POSITION_MANAGER_CALL`, `V4_INITIALIZE_POOL`, `V4_POSITION_MANAGER_CALL`, `RESOLVE`, `V4_PROTOCOL_FEE_UPDATE`, `V3_PROTOCOL_FEE_UPDATE` and `EXECUTE_SUB_PLAN`. Swaps, transfers, wraps, sweeps and the Across deposit run as internal calls and revert the whole transaction regardless of the flag; to tolerate their failure, wrap them in an `EXECUTE_SUB_PLAN` that sets it. Some failures are never swallowed, with the flag set or through any `EXECUTE_SUB_PLAN`: the nested-execution gate (`NestedExecutionNotPermitted`), which `V4_POSITION_MANAGER_CALL` also trips inside any open PoolManager unlock because `modifyLiquidities` must open its own; and a command failure that leaves the router under 1/64 of the gas the command started with (`InsufficientGas`), which is what EIP-150 leaves behind a direct callee that ran out. The gas limit is the submitter's choice, so a starved call must not pass for a tolerated one. The check covers the command's direct callee only: if that callee's own call runs out, the callee reverts normally, the router keeps about 2/64, and the failure is tolerated like any other. That includes an `EXECUTE_SUB_PLAN` whose swap or pool call is starved. A route that must not skip a leg should follow it with a required check, such as `BALANCE_CHECK_ERC20` on the leg's recipient, rather than rely on the gas check. If using this flag, be careful to include further commands that will remove any funds that could be left unused in the `UniversalRouter` contract.

- `r` is one bit of reserved space. This will allow us to increase the space used for commands, or add new flags in future.

- `command` is a 6 bit unique identifier for the command that should be carried out. The values of these commands can be found within Commands.sol, or can be viewed in the table below.

```
   ┌──────┬───────────────────────────────┐
   │ 0x00 │  V3_SWAP_EXACT_IN             │
   ├──────┼───────────────────────────────┤
   │ 0x01 │  V3_SWAP_EXACT_OUT            │
   ├──────┼───────────────────────────────┤
   │ 0x02 │  PERMIT2_TRANSFER_FROM        │
   ├──────┼───────────────────────────────┤
   │ 0x03 │  PERMIT2_PERMIT_BATCH         │
   ├──────┼───────────────────────────────┤
   │ 0x04 │  SWEEP                        │
   ├──────┼───────────────────────────────┤
   │ 0x05 │  TRANSFER                     │
   ├──────┼───────────────────────────────┤
   │ 0x06 │  PAY_PORTION                  │
   ├──────┼───────────────────────────────┤
   │ 0x07 │  -------                      │
   ├──────┼───────────────────────────────┤
   │ 0x08 │  V2_SWAP_EXACT_IN             │
   ├──────┼───────────────────────────────┤
   │ 0x09 │  V2_SWAP_EXACT_OUT            │
   ├──────┼───────────────────────────────┤
   │ 0x0a │  PERMIT2_PERMIT               │
   ├──────┼───────────────────────────────┤
   │ 0x0b │  WRAP_ETH                     │
   ├──────┼───────────────────────────────┤
   │ 0x0c │  UNWRAP_WETH                  │
   ├──────┼───────────────────────────────┤
   │ 0x0d │  PERMIT2_TRANSFER_FROM_BATCH  │
   ├──────┼───────────────────────────────┤
   │ 0x0e │  BALANCE_CHECK_ERC20          │
   ├──────┼───────────────────────────────┤
   │ 0x0f │  UNWRAP_WETH_EXACT            │
   ├──────┼───────────────────────────────┤
   │ 0x10 │  V4_SWAP                      │
   ├──────┼───────────────────────────────┤
   │ 0x11 │  V3_POSITION_MANAGER_PERMIT   │
   ├──────┼───────────────────────────────┤
   │ 0x12 │  V3_POSITION_MANAGER_CALL     │
   ├──────┼───────────────────────────────┤
   │ 0x13 │  V4_INITIALIZE_POOL           │
   ├──────┼───────────────────────────────┤
   │ 0x14 │  V4_POSITION_MANAGER_CALL     │
   ├──────┼───────────────────────────────┤
   │ 0x15 │  RESOLVE                      │
   ├──────┼───────────────────────────────┤
   │ 0x16 │  V4_PROTOCOL_FEE_UPDATE       │
   ├──────┼───────────────────────────────┤
   │ 0x17 │  V3_PROTOCOL_FEE_UPDATE       │
   ├──────┼───────────────────────────────┤
   │ 0x18-│  -------                      │
   │ 0x20 │                               │
   ├──────┼───────────────────────────────┤
   │ 0x21 │  EXECUTE_SUB_PLAN             │
   ├──────┼───────────────────────────────┤
   │ 0x22-│  -------                      │
   │ 0x3f │                               │
   └──────┴───────────────────────────────┘
```

Note that some of the commands in the middle of the series are unused. These gaps allowed us to create gas-efficiencies when selecting which command to execute.

`UNWRAP_WETH_EXACT` takes `(recipient, amount)` and unwraps an exact amount of the contract's WETH, reverting if the balance is insufficient.

`PERMIT2_TRANSFER_FROM` pulls from the caller, and every `PERMIT2_TRANSFER_FROM_BATCH` detail must name the caller as `from`. Both resolve their recipients through the same sentinel table as every other recipient field: `ActionConstants.MSG_SENDER` (address 1) delivers to the caller and `ActionConstants.ADDRESS_THIS` (address 2) to the router. `BALANCE_CHECK_ERC20` resolves its `owner` the same way, so a plan can check the caller's or the router's balance by sentinel.

`V2_SWAP_EXACT_OUT` is all-or-nothing: it measures what the recipient actually receives and reverts with `V2TooLittleReceived` if that is less than `amountOut`, even by 1 wei. A token anywhere on the path that delivers less than the amount transferred, whether through a transfer fee, withholding, or share-based rounding such as stETH (which typically delivers 1-2 wei less), therefore makes the route revert. Swap such tokens with `V2_SWAP_EXACT_IN` instead. Both v2 swap commands measure delivery across the final hop only, so a recipient that is itself a pair earlier on the path is not credited with the tokens the route moved through it on the way.

`V4_SWAP` takes an encoded v4 action plan `(bytes actions, bytes[] params)` and runs it through the router's `V4Router`. Exact-output swaps are all-or-nothing and revert on a shortfall. An exact-output swap paid from the router's own balance (`payerIsUser = false`, or a native input) spends only what the route actually costs, so whatever the plan pre-funded beyond that stays in the router. Such a plan must end with a full-balance return such as `SWEEP` for each input currency, since any balance left in the router can be swept by anyone. A hook that funds the swap's input itself is the extreme case: the route costs nothing, so the entire pre-funded amount stays in the router and must be swept back.

`RESOLVE` takes `(address resolver, bytes context)` and performs a bounded, read-only `staticcall` to `resolver.resolveAmount(context)` (see `IAmountResolver`), storing the returned value in a transient register. A later command in the same plan can then use that value as an amount by passing the `Constants.USE_RESOLVED_AMOUNT` sentinel (`type(uint128).max`, the top of the `uint128` v4 amount range) in place of a literal. This is supported by every exact amount the router moves: the `amountIn`/`amountOut` of the v2/v3 swap commands and of every v4 swap action inside `V4_SWAP`, the `amount` of the v4 `SETTLE` and `TAKE` actions, the `amount` of `PERMIT2_TRANSFER_FROM` and of each `PERMIT2_TRANSFER_FROM_BATCH` detail, the value of `TRANSFER`, the `amount` of `WRAP_ETH` and `UNWRAP_WETH_EXACT`, and the `inputAmount` of `ACROSS_V4_DEPOSIT_V3`. Minimums, caps and thresholds (`amountOutMin`, `amountInMax`, `SWEEP`'s `amountMin`, `UNWRAP_WETH`'s `amountMin`, `BALANCE_CHECK_ERC20`'s `minBalance`, and the v4 `SETTLE_ALL`, `TAKE_ALL` and `CLEAR_OR_TAKE` bounds), portions (`PAY_PORTION`, `PAY_PORTION_FULL_PRECISION`, v4 `TAKE_PORTION`) and signed Permit2 permit amounts never read the sentinel. For `ACROSS_V4_DEPOSIT_V3` only the input is resolved: `outputAmount` stays the literal set when the route was built, so as with a `CONTRACT_BALANCE` input, leave enough room between the expected input and `outputAmount` for the relayer fee, or a lower-than-expected input can leave the deposit unfilled until `fillDeadline`. This lets a route obtain an amount that is only known onchain at execution time (for example, a live lending-position debt) instead of baking an offchain guess into calldata. One register is shared by a plan and all of its sub-plans, and every consumer reads the latest value written: a sub-plan starts with its parent's value, and a `RESOLVE` inside a sub-plan that succeeds replaces the parent's value for the parent's later commands. If an `EXECUTE_SUB_PLAN` with `FLAG_ALLOW_REVERT` fails, all of the sub-plan's writes are undone with it, its `RESOLVE` included, so the parent keeps the value it had before the sub-plan ran. The register is cleared when the top-level `execute` returns. Because the resolver is invoked via `staticcall` and at most one word of returndata is copied, a resolver can neither mutate state nor grief the router with a return bomb. A resolver that reverts, returns fewer than 32 bytes, or returns zero fails the command under the usual `FLAG_ALLOW_REVERT` semantics: zero is not an amount any command can act on, and the v4 swap helpers would read it as `OPEN_DELTA`. Every failure clears the register (unless it happens inside a sub-plan that then reverts, which undoes the clear along with everything else the sub-plan did), and a command that consumes the sentinel while the register is empty reverts with `ResolvedAmountUnset`, so a tolerated RESOLVE failure can only be followed by consumers inside an `EXECUTE_SUB_PLAN` that also allows revert.

`V4_PROTOCOL_FEE_UPDATE` takes `(PoolKey key)` and `V3_PROTOCOL_FEE_UPDATE` takes `(address pool)`. Each pokes the protocol fee adapter that governance installed as the controller (the v4 `PoolManager.protocolFeeController()`, or the v3 factory `owner()`), read onchain so the router holds no adapter address, which pushes that pool's resolved protocol fee into pool state. Newly created pools initialize with no protocol fee, so a route can activate it in the same transaction as the first swap rather than waiting on the offchain keeper. The poke follows the same failure semantics as the other call-based commands: a revert from the adapter surfaces as `ExecutionFailed` unless `FLAG_ALLOW_REVERT` is set. Where the protocol is deployed but no adapter is installed, the call targets `address(0)` and is a no-op. Reading the controller is not covered by `FLAG_ALLOW_REVERT`: on a chain without a v4 `PoolManager` (or v3 factory) the command reverts the whole `execute`, so only include it on chains where that protocol is deployed.

#### How the input bytes are structures

Each input bytes string is merely the abi encoding of a set of parameters. Depending on the command chosen, the input bytes string will be different. For example:

The inputs for `V3_SWAP_EXACT_IN` is the encoding of 5 parameters:

- `address` The recipient of the output of the trade
- `uint256` The amount of input tokens for the trade
- `uint256` The minimum amount of output tokens the user wants
- `bytes` The UniswapV3 path you want to trade along
- `bool` A flag for whether the input funds should come from the caller (through Permit2) or whether the funds are already in the UniversalRouter

Whereas in contrast `CRYPTOPUNKS` has just 3 parameters encoded:

- `uint256` The ID of the punk you wish to purchase
- `address` The recipient of the punk
- `uint256` The amount of ETH to pay for the punk

Encoding parameters in a bytes string in this way gives us maximum flexiblity to be able to support many commands which require different datatypes in a gas-efficient way.

For a more detailed breakdown of which parameters you should provide for each command take a look at the `Dispatcher.dispatch` function, or alternatively at the `ABI_DEFINITION` mapping in `planner.ts`.

Developer documentation to give a detailed explanation of the inputs for every command will be coming soon!

## Usage

### To Compile and Run Tests

1. Clone the repository with all submodules

Clone the repository with:
```
git clone --recurse-submodules https://github.com/Uniswap/universal-router.git
```

2. Create `.env` file with your fork/mainnet RPC URL

```
FORK_URL='https://your-mainnet-rpc-url'
```

3. Run yarn commands to compile and test

### To Run Hardhat Tests

```console
yarn install
yarn compile
yarn test:hardhat
```

If you run into an issue on `yarn compile` where it cannot find the dependencies in the lib folder try to clone all the submodules with:
```
git submodule update --init --recursive
```

#### To Update Hardhat Gas Snapshots

```console
yarn test:gas
```

### To Run Forge Tests

```console
forge install
forge build
forge test
```
## Integrating

1. Install the latest version of `@uniswap/universal-router` package.
2. Add git submodules for contracts that aren't a node package. Make sure there's an empty `.gitmodules` file. Then run:
    ```bash
      git submodule add https://github.com/transmissions11/solmate
      git submodule add https://github.com/Uniswap/permit2
    ```
3. You should now be able to import contracts from universal-router and compile.

## Contributions
Before you submit your PR, run all of the following and commit the changes:
```bash
# make sure all tests pass this will also update gas snapshots
yarn test:all

# lint code
yarn prettier:fix
```

If you are only concerned with investigating gas diffs, you can run this command to only run gas tests
```bash
yarn test:gas
```

### To Deploy

Fill out parameters in `script/deployParameters/Deploy<network>.s.sol`

```console
forge script --broadcast \
--rpc-url <RPC-URL> \
--private-key <PRIVATE_KEY> \
--sig 'run()' \
script/deployParameters/Deploy<network>.s.sol:Deploy<network>
```

### To Deploy and Verify

```console
forge script --broadcast \
--rpc-url <RPC-URL> \
--private-key <PRIVATE-KEY> \
--sig 'run()' \
script/deployParameters/Deploy<network>.s.sol:Deploy<network> \
--etherscan-api-key <ETHERSCAN-API-KEY> \
--verify
```

#### To Deploy Permit2 Alongside UniversalRouter

Fill out parameters in `scripts/deployParameters/<network>.json`

```console
forge script --broadcast \
--rpc-url <RPC-URL> \
--private-key <PRIVATE_KEY> \
--sig 'runAndDeployPermit2(string)' \
script/deployParameters/DeployUniversalRouter.s.sol:DeployUniversalRouter \
<pathToJSON>
```

### Deploying on Ethereum L1 after the Amsterdam upgrade

Amsterdam (Glamsterdam) adds state gas for deployed code (EIP-8037, 1,530 gas per byte). A large contract then needs more than 2^24 (16,777,216) gas to deploy. For example, a v4 PoolManager deployment (24,009 bytes of code) used 37,435,950 gas on Sepolia.

The local `forge script` simulation uses the gas rules of the configured `evm_version`, which is older than Amsterdam. It sets a gas limit that is too low, and the deployment transaction reverts on chain. For the PoolManager example, the simulation set a gas limit of 7,256,884.

On a chain that runs Amsterdam, add `--skip-simulation` to the deploy commands above. forge then gets the gas limit of each transaction from `eth_estimateGas` on the RPC node, multiplied by `--gas-estimate-multiplier` (default 130). Fund the deployer for the higher gas cost. The PoolManager example used 37,435,950 gas with Amsterdam rules and 5,253,854 gas with Osaka rules. Do not use `--gas-limit` for this. In `forge script` it sets the block gas limit of the local simulation, not the gas limit of the transaction.
