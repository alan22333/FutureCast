import { ethers } from "ethers"
import { useState } from "react"
function Resolve({ toggleResolve, issue, market, provider }) {
  
  const [winningOption, setWinningOption] = useState(0)

  const handleResolve = async () => {
    const signer = await provider.getSigner()
    const transaction =  await market.connect(signer).resolveIssue(issue.id, winningOption);
  };

  return (
    <div>

      <h1>
        Resolve {issue.description}
      </h1>
      {
        // disply the options
      }
      <button onClick={handleResolve}>
        Resolve
      </button>
      <button onClick={toggleResolve}>
        Cancel
      </button>
    </div>
  );
}

export default Resolve;