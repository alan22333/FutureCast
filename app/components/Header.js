import { ethers } from "ethers";

function Header({ account, setAccount }) {
  return (
    <header>
      <p>Prediction Market</p>
      <button>connect</button>
    </header>
  );
}
export default Header;