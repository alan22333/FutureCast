// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.28;

contract Market {
    // Owner of the contract
    address public owner;

    // Fee for creating an issue
    uint public immutable fee;

    // Total fees collected
    uint public feePool;

    struct Issue {
        string description; // Issue description
        string[] options; // Options for the issue
        uint deadline; // Deadline for the issue
        uint pool; // Total pool
        bool isResolved; // Is the issue resolved
        uint winningOption; // The winning option index
    }

    // Mapping: IssueId => (user => (optionId => amount))
    mapping(uint => mapping(address => mapping(uint => uint))) private bets;

    // Mapping: IssueId => (optionId => amount)
    mapping(uint => mapping(uint => uint)) private optionPool;

    // List of issues
    Issue[] public issues;

    // Mapping: creator => issueIds (allow multiple issues by the same creator)
    mapping(address => uint[]) public creatorIssues;

    // Mapping: IssueId => (user => claimed) to prevent double claims
    mapping(uint => mapping(address => bool)) private claimedRewards;

    // Events
    event IssueCreated(uint indexed issueId, string description, address indexed creator, uint deadline);
    event BetPlaced(uint indexed issueId, address indexed user, uint option, uint amount);
    event IssueResolved(uint indexed issueId, uint winningOption);
    event FeeWithdrawn(address indexed owner, uint amount);

    // Modifiers
    modifier onlyOwner() {
        require(msg.sender == owner, "Only owner can call this function");
        _;
    }

    modifier issueExists(uint _issueId) {
        require(_issueId < issues.length, "Issue does not exist");
        _;
    }

    modifier issueNotResolved(uint _issueId) {
        require(!issues[_issueId].isResolved, "Issue is already resolved");
        _;
    }

    modifier issueDeadlinePassed(uint _issueId) {
        require(block.timestamp >= issues[_issueId].deadline, "Deadline has not passed yet");
        _;
    }

    constructor(uint _fee) {
        require(_fee > 0, "Fee should be greater than 0");
        owner = msg.sender;
        fee = _fee;
    }

    // Get issue by ID
    function getIssue(uint _issueId)
        public
        view
        issueExists(_issueId)
        returns (Issue memory)
    {
        return issues[_issueId];
    }

    // Get bet
    function getBet(uint _issueId, uint _option)
        public
        view
        issueExists(_issueId)
        returns (uint)
    {
        return bets[_issueId][msg.sender][_option];
    }

    // Get option pool
    function getOptionPool(uint _issueId, uint _option)
        public
        view
        issueExists(_issueId)
        returns (uint)
    {
        return optionPool[_issueId][_option];
    }

    // Get all issues by creator
    function getIssuesByCreator(address _creator)
        public
        view
        returns (uint[] memory)
    {
        return creatorIssues[_creator];
    }

    // Get all issues
    function getAllIssues()
        public
        view
        returns (Issue[] memory)
    {
        return issues;
    }

    // Create a new issue
    function createIssue(string memory _description, 
    string[] memory _options, uint _deadline)
        public
        payable
    {
        require(_options.length > 1, "Options should be more than 1");
        require(_deadline > block.timestamp, "Deadline should be in the future");
        require(msg.value >= fee, "Insufficient fee");

        uint issueId = issues.length;
        issues.push(Issue({
            description: _description,
            options: _options,
            deadline: _deadline,
            pool: 0,
            isResolved: false,
            winningOption: 0
        }));

        creatorIssues[msg.sender].push(issueId); // Record all issue IDs by the creator 
        feePool += fee; // Collect the fee

        // 用爱发电
        // if (msg.value > fee) { // Return excess fees
        //     payable(msg.sender).transfer(msg.value - fee);
        // }
        emit IssueCreated(issueId, _description, msg.sender, _deadline);
    }

    // Place a bet on an issue
    function placeBet(uint _issueId, uint _optionId, uint _amount)
        public
        payable
        issueExists(_issueId)
        issueNotResolved(_issueId)
    {
        require(_optionId < issues[_issueId].options.length, "Option does not exist");
        require(msg.value == _amount, "Amount must match value sent");

        bets[_issueId][msg.sender][_optionId] += _amount;
        optionPool[_issueId][_optionId] += _amount;
        issues[_issueId].pool += _amount;

        emit BetPlaced(_issueId, msg.sender, _optionId, _amount);
    }

    // Resolve an issue
    function resolveIssue(uint _issueId, uint _winningOption)
        public
        onlyOwner
        issueExists(_issueId)
        issueNotResolved(_issueId)
        issueDeadlinePassed(_issueId)
    {
        require(_winningOption < issues[_issueId].options.length, "Invalid winning option");

        issues[_issueId].isResolved = true;
        issues[_issueId].winningOption = _winningOption;

        // Project team takes a 10% service fee
        uint service = issues[_issueId].pool / 10;
        feePool += service;
        issues[_issueId].pool -= service;

        emit IssueResolved(_issueId, _winningOption);
    }

    // Claim reward for a resolved issue
    function claim(uint _issueId)
        public
        issueExists(_issueId)
    {
        require(issues[_issueId].isResolved, "Issue is not resolved");
        require(!claimedRewards[_issueId][msg.sender], "Reward already claimed"); // Check if already claimed 

        uint amount = bets[_issueId][msg.sender][issues[_issueId].winningOption];
        require(amount > 0, "You have no winning bet");

        // Mark reward as claimed
        claimedRewards[_issueId][msg.sender] = true;
        bets[_issueId][msg.sender][issues[_issueId].winningOption] = 0;
        issues[_issueId].pool -= amount;

        uint reward = computeReward(_issueId);

        // Interactions
        (bool success, ) = msg.sender.call{value: reward}("");
        require(success, "Transfer failed");
    }



    // Compute the reward for a user
    function computeReward(uint _issueId) private view returns (uint) {
        Issue storage issue = issues[_issueId];
        uint win = issue.winningOption;
        uint amount = bets[_issueId][msg.sender][win];
        uint total = optionPool[_issueId][win];

        require(total > 0, "No bets placed on winning option");
        require(issue.pool >= amount, "Insufficient pool balance");

        return (amount * issue.pool) / total; // Adjusted for precision
    }


    // Withdraw the collected fees
    function withdrawFee()
        public
        onlyOwner
    {
        uint amount = feePool;
        feePool = 0;

        (bool success, ) = owner.call{value: amount}("");
        require(success, "Fee withdrawal failed");

        emit FeeWithdrawn(owner, amount);
    }

    // Fallback function
    receive() external payable {}

    // Transfer ownership
    function transferOwnership(address _newOwner)
        public
        onlyOwner
    {
        owner = _newOwner;
    }

}
