function t = licenseTimeout(newValue)
    % licenseTimeout Get or set the FlexLM license timeout (in seconds) used for Nastran runs.
    %
    % Nastran makes several license-server calls on start-up and each can wait for the full
    % FLEXLM_TIMEOUT. A large value (e.g. a machine-wide 5 s) can add 10s of seconds to every
    % run, while a small value (the default here, 0.5 s) makes start-up fast but may cause
    % checkouts to fail on a slow network.
    %
    % t = ads.nast.licenseTimeout()      returns the current value (default 0.5 s)
    % ads.nast.licenseTimeout(2)         stores a new value as a MATLAB preference
    % ads.nast.licenseTimeout([])        clears the preference (back to the default)
    %
    % Set to NaN to leave the FLEXLM_TIMEOUT environment variable untouched.
    arguments
        newValue double = double.empty
    end
    group = 'ADS_Nastran'; name = 'license_timeout'; default = 0.5;
    if nargin > 0
        if isempty(newValue)
            if ispref(group,name), rmpref(group,name); end
        else
            setpref(group,name,newValue);
        end
    end
    t = getpref(group,name,default);
end
