{
  buildPythonPackage,
  fetchPypi,
  setuptools,
}:
buildPythonPackage rec {
  pname = "ipip-ipdb";
  version = "1.6.1";
  src = fetchPypi {
    inherit pname version;
    hash = "sha256-Tzlvj4saL8f+PEHhsFtHmqyaobwxC1sBgtuqU3bcC7k=";
  };
  pyproject = true;
  build-system = [ setuptools ];
  pythonImportsCheck = [ "ipdb" ];
}
