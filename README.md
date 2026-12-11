# (Aeroelastic Development Suite) ADS
A collection of functions and classes to generate Nastran models programmatically and run in Nastran.
Works well with BAFF to create generic geometries and run analysis 

**This repository is currently under heavy development**

## Getting Started

- Install with [pim](https://github.com/DCRG-Bristol/pim), which also installs the packages ADS depends on (see `requirements.txt`):
    - `pim install -u https://github.com/DCRG-Bristol/ads.git`
    - or, to work on a local clone: `pim install -u <path/to/ads> --local -e`
- Or clone / download the repository, add the folder `tbx` to the path, and install the packages in `requirements.txt` yourself.
- have a look at the examples in the 'Examples' folder to get a flavour of what you can currently do.

### Prerequisites

Requires MATLAB R2022a (9.12) or later. The toolbox was developed on R2022a, but the test suite is only run (in CI) on the latest MATLAB release, so older releases are not tested. Each GitHub release says which MATLAB version it was tested with.

Requires these packages (all listed in `requirements.txt`):
- [BAFF](https://github.com/DCRG-Bristol/baff), to describe the geometry that is converted to an FE model
- [Matran](https://github.com/DCRG-Bristol/matran) (the `mni` package), to read and write Nastran files
- [matlab-utilities](https://github.com/DCRG-Bristol/matlab-utilities) (the `dcrg` package, `SI`, `Log`, ...)

Running an analysis needs a licence for MSC Nastran (Windows). The first run asks for the location of `nastran.exe`.

## Running the tests

`runtests('tests')` from the repository folder. The tests build FE models and write the Nastran input files, but do not run Nastran.


## Contributing


## Versioning

We use [SemVer](http://semver.org/) for versioning. For the versions available, see the [tags on this repository](https://github.com/dcrg-bristol/ads/tags). 

## Authors
* **fh9g12**

## License

This project is licensed under the Apache License - see the LICENSE.md file for details
