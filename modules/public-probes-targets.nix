# What every public endpoint must answer, and from where it is probed - the
# data behind modules/public-probes.nix (the probes on zummi and grammi) and
# the PublicProbeMissing series in hosts/grammi/alerting/hosts-services.nix. admin/nixlab#169.
#
# The endpoints come from inventory.json: every endpoint with exposure
# "public" of a service that runs on a lab host. A new public endpoint
# without an entry in `checks` below stops the evaluation, so nothing goes
# public unprobed. Services without hosts (public-docs on GitHub Pages) are
# not the lab's to watch.
#
# Endpoints with a port (admin/nixlab#882): the mail listeners. Their check
# comes from `portChecks` by port, not from `checks` by service - one
# service (stalwart) serves the web UI on 443 and SMTP, submissions and
# IMAPS on their own ports. The probe speaks just enough of the protocol to
# see the banner and the certificate: SMTP says EHLO, STARTTLS and QUIT and
# sends no mail; submissions and IMAPS read the banner over TLS and log out
# without logging in.
#
# Each check is probed twice, over IPv4 and over IPv6, without falling back
# from one to the other: a broken AAAA record or IPv6 route shows as its own
# failure instead of hiding behind a working IPv4.
#
# Port 80 (admin/nixlab#234): it does nothing but redirect to https, for
# every name. Probed for every web endpoint the lab serves itself - public
# and mesh ones on their own host, proxy ones on the reverse proxy's host -
# by name, and once per host and kind of address also with `Host:
# localhost` and an unknown name, the two cases that once got a page
# instead (modules/web-baseline.nix has the default servers). Mesh names
# are probed from grammi, the rest as above. The appliances' own web
# interfaces (LuCI, cameras) are probed from ursalia, see applianceProbes.
#
# Public view, not the prober's (admin/nixlab#954): a public name can also
# have a NetBird DNS zone that points it at the mesh address
# (terraform/netbird/mesh-services.tf, mail.homelab.example), and the probers
# are mesh peers. So probes of public and proxy names never resolve the
# name themselves: they connect to the public address of the host the name
# lands on (lab.publicAddresses, lib/public-addresses.json) and send the
# name as Host header and TLS server name. Whether the public DNS points
# the name at that address is a probe of its own per name and family
# (dnsProbes), asked of the lab's upstream resolvers over DoT
# (modules/public-probes.nix). Mesh names still resolve through the
# prober's own resolver - inside the mesh that is the answer that counts.
{
  lib,
  inventory,
  # lab.publicAddresses: host -> { ipv4, ipv6 }.
  publicAddresses,
}:
let
  # path: what to request. status: the one status code that counts as
  # success. body: regular expressions the body must all match (Go RE2,
  # multi-line), given the endpoint's fqdn.
  #
  # A 401 or 403 is the expected answer where the service itself answers it:
  # it proves the request reached the service and not an error page of nginx
  # in front of it.
  checks = {
    pocket-id = [
      {
        path = "/.well-known/openid-configuration";
        status = 200;
        body = fqdn: [ ''"issuer": *"https://${lib.escapeRegex fqdn}"'' ];
      }
    ];
    # The issuer proves the request reached Stalwart through the public
    # allowlist; / is mesh only and answers 403 from outside
    # (hosts/sunni/webmail.nix).
    stalwart = [
      {
        path = "/.well-known/openid-configuration";
        status = 200;
        body = fqdn: [ ''"issuer": *"https://${lib.escapeRegex fqdn}'' ];
      }
      {
        path = "/";
        status = 403;
        body = _: [ ];
      }
    ];
    bulwark = [
      {
        path = "/api/health";
        status = 200;
        body = _: [ ''"status": *"(healthy|degraded)"'' ];
      }
    ];
    garage = [
      {
        path = "/";
        status = 403;
        body = _: [ "<Code>AccessDenied</Code>" ];
      }
    ];
    opencloud = [
      {
        path = "/status.php";
        status = 200;
        body = _: [
          ''"installed": *true''
          ''"maintenance": *false''
        ];
      }
    ];
    # /healthz covers Chhoto's database on its health port, / its main port.
    # systemd cannot see either failure: Chhoto hung with its unit active and
    # nginx answered 502 to everything (nixlab#237).
    shortener = [
      {
        path = "/healthz";
        status = 200;
        body = _: [ "^healthy\\s*$" ];
      }
      {
        path = "/";
        status = 200;
        body = _: [ ];
      }
    ];
  };

  # By port, for the endpoints that carry one (see the top of this file).
  # expect/send are blackbox's tcp query_response steps; `send` gets a
  # newline from blackbox, the "\r" in front of it makes the CRLF the mail
  # protocols want. ehlo: the name the prober says EHLO with.
  portChecks = {
    # Traccar's ingest for Teltonika trackers (hosts/grammi/traccar.nix): the
    # TLS handshake and the certificate only. The protocol is binary and the
    # server speaks second, so there is no banner to expect.
    "5027" = _: {
      name = "Teltonika ingest 5027";
      tls = true;
      queryResponse = [ ];
    };
    "25" = ehlo: {
      name = "SMTP 25, STARTTLS";
      tls = false;
      queryResponse = [
        { expect = "^220 "; }
        { send = "EHLO ${ehlo}\r"; }
        { expect = "^250 "; }
        { send = "STARTTLS\r"; }
        { expect = "^220 "; }
        { starttls = true; }
        { send = "QUIT\r"; }
      ];
    };
    "465" = _: {
      name = "submissions 465";
      tls = true;
      queryResponse = [
        { expect = "^220 "; }
        { send = "QUIT\r"; }
      ];
    };
    "993" = _: {
      name = "IMAPS 993";
      tls = true;
      queryResponse = [
        { expect = "^\\* OK"; }
        { send = "a1 LOGOUT\r"; }
      ];
    };
  };
  # Who probes a port, where not the host proberFor names. SMTP on 25 comes
  # from grammi (Realtox): IONOS documents outbound port 25 as blocked by
  # default on its servers (unblocked on request), and nothing in this
  # repository says zummi may connect out on 25. Realtox is another provider
  # than sunni (eth-services), and aldrin, also at Realtox, already hands
  # mail to sunni:25 as the backup MX (#853). 465 and 993 are not blocked
  # anywhere by default and stay on zummi.
  portProbers."25" = "grammi";

  # From another provider than the service: zummi (IONOS, Berlin) probes
  # everything on aldrin (Realtox, Düsseldorf), and grammi, at Realtox too,
  # probes what runs on zummi.
  proberFor = service: if lib.elem "zummi" service.hosts then "grammi" else "zummi";

  # The public address of the one host a public name lands on, for the
  # given family ("4" or "6").
  publicAddressOf =
    fqdn: lands: family:
    let
      landing =
        if lib.length lands == 1 then
          lib.head lands
        else
          throw "modules/public-probes-targets.nix: ${fqdn} lands on ${lib.concatStringsSep ", " lands}; a public probe pins one host's address";
      address = (publicAddresses.${landing} or { }).${"ipv" + family} or null;
    in
    if address == null then
      throw "modules/public-probes-targets.nix: ${fqdn} lands on ${landing}, which has no public IPv${family} address in lab.publicAddresses"
    else
      address;

  # How an address goes into a URL.
  urlHost = address: if lib.hasInfix ":" address then "[${address}]" else address;

  publicEndpoints = lib.concatLists (
    lib.mapAttrsToList (
      id: s:
      map (e: {
        inherit id;
        service = s;
        inherit (e) fqdn;
        port = e.port or null;
        lands = s.hosts;
      }) (lib.filter (e: e.exposure == "public" && e ? fqdn) (s.endpoints or [ ]))
    ) (lib.filterAttrs (_: s: (s.hosts or null) != null && s.hosts != [ ]) inventory.services)
  );

  # --- Port 80 ----------------------------------------------------------------
  services = inventory.services;
  hostsOf = id: if services ? ${id} then services.${id}.hosts or null else null;

  # Where a request for the endpoint lands: its own hosts, or for a proxied
  # one the hosts of what it goes through. Endpoints with a port of their
  # own are not web on 80/443; ones that land outside the lab (a provider's
  # proxy) are not the lab's to probe.
  webEndpoints = lib.concatLists (
    lib.mapAttrsToList (
      id: s:
      map
        (e: {
          inherit id;
          inherit (e) fqdn exposure;
          lands = if e.exposure == "proxy" then hostsOf e.via else s.hosts or null;
        })
        (
          lib.filter (
            e:
            (e.fqdn or null) != null
            && (e.port or null) == null
            && lib.elem e.exposure [
              "public"
              "mesh"
              "proxy"
            ]
          ) (s.endpoints or [ ])
        )
    ) services
  );
  web = lib.filter (ep: ep.lands != null && ep.lands != [ ]) webEndpoints;

  redirectProber =
    ep:
    if ep.exposure == "mesh" then
      (if lib.elem "grammi" ep.lands then "zummi" else "grammi")
    else
      proberFor { hosts = ep.lands; };

  # One endpoint per host and kind of address carries the Host-header
  # variants: a host's public and mesh addresses can have different default
  # servers (aldrin binds its public vhosts to the public address).
  key =
    ep: "${lib.concatStringsSep "+" ep.lands} ${if ep.exposure == "mesh" then "mesh" else "public"}";
  representatives = lib.attrValues (
    lib.foldl' (acc: ep: if acc ? ${key ep} then acc else acc // { ${key ep} = ep; }) { } (
      lib.sort (a: b: a.fqdn < b.fqdn) web
    )
  );

  redirectVariants = [
    {
      name = "name";
      host = null;
    }
    {
      name = "localhost";
      host = "localhost";
    }
    {
      name = "unknown";
      host = "nonexistent.invalid";
    }
  ];

  redirectProbesOf =
    ep: variants:
    lib.concatMap (
      v:
      map
        (
          family:
          let
            # Mesh names by name, through the prober's resolver; the rest
            # pinned to the public address, see the top of this file.
            pinned = ep.exposure != "mesh";
          in
          {
            kind = "http";
            inherit (ep) id fqdn;
            path = "/ (port 80${lib.optionalString (v.host != null) ", Host: ${v.host}"})";
            status = [
              301
              308
            ];
            inherit family;
            body = [ ];
            hostHeader =
              if v.host != null then
                v.host
              else if pinned then
                ep.fqdn
              else
                null;
            serverName = null;
            location = "^https://";
            prober = redirectProber ep;
            url =
              if pinned then
                "http://${urlHost (publicAddressOf ep.fqdn ep.lands family)}/"
              else
                "http://${ep.fqdn}/";
            module = "${ep.id}-${lib.replaceStrings [ "." ] [ "-" ] ep.fqdn}-http-${v.name}-ip${family}";
          }
        )
        [
          "4"
          "6"
        ]
    ) variants;

  redirectProbes =
    lib.concatMap (ep: redirectProbesOf ep (lib.take 1 redirectVariants)) web
    ++ lib.concatMap (ep: redirectProbesOf ep (lib.drop 1 redirectVariants)) representatives;

  # --- Appliances (nixlab#372) ------------------------------------------------
  # Home devices with `web.http` "redirect" in inventory.json: port 80 by
  # address, IPv4 only, from ursalia - the one prober inside the home
  # network; gruffi lets it reach port 80 of exactly these
  # (openwrt/web-probe-targets.nix feeds both). A device's own firmware picks
  # the redirect code (Reolink answers 302, NanoKVM 307), so any
  # redirect counts as long as it points at https.
  applianceProbes =
    map
      (t: {
        kind = "http";
        id = t.name;
        fqdn = t.name;
        path = "/ (port 80)";
        status = [
          301
          302
          307
          308
        ];
        family = "4";
        body = [ ];
        hostHeader = null;
        serverName = null;
        location = "^https://";
        prober = "ursalia";
        url = "http://${t.address}/";
        module = "appliance-${t.name}-http-ip4";
      })
      (
        import ../openwrt/web-probe-targets.nix {
          inherit lib;
          inherit (inventory) hosts;
        }
      );

  # A mail listener (an endpoint with a port): one TCP probe per family,
  # pinned to the public address like the web probes; the certificate is
  # checked against the endpoint's name.
  portProbesOf =
    ep:
    let
      prober = portProbers.${toString ep.port} or (proberFor ep.service);
      # The prober's own name in the endpoint's domain, e.g. zummi.homelab.example.
      ehlo = "${prober}.${lib.concatStringsSep "." (lib.drop 1 (lib.splitString "." ep.fqdn))}";
      check =
        (portChecks.${toString ep.port}
        or (throw "modules/public-probes-targets.nix: ${ep.fqdn}:${toString ep.port} (service ${ep.id}) is public in inventory.json but has no entry in `portChecks`")
        )
          ehlo;
    in
    map
      (family: {
        kind = "tcp";
        inherit (ep) id fqdn;
        path = " (${check.name})";
        inherit family prober;
        inherit (check) tls queryResponse;
        serverName = ep.fqdn;
        url = "${urlHost (publicAddressOf ep.fqdn ep.lands family)}:${toString ep.port}";
        module = "${ep.id}-${
          lib.replaceStrings [ "." ] [ "-" ] ep.fqdn
        }-tcp${toString ep.port}-ip${family}";
      })
      [
        "4"
        "6"
      ];
  httpProbesOf =
    ep:
    let
      list =
        checks.${ep.id}
          or (throw "modules/public-probes-targets.nix: ${ep.fqdn} (service ${ep.id}) is public in inventory.json but has no entry in `checks`");
    in
    lib.concatLists (
      lib.imap0 (
        i: c:
        map
          (family: {
            kind = "http";
            inherit (ep) id fqdn;
            inherit (c) path;
            status = [ c.status ];
            inherit family;
            body = c.body ep.fqdn;
            # Pinned to the public address, see the top of this file.
            hostHeader = ep.fqdn;
            serverName = ep.fqdn;
            location = null;
            prober = proberFor ep.service;
            url = "https://${urlHost (publicAddressOf ep.fqdn ep.lands family)}${c.path}";
            # The blackbox module this probe uses, unique per check and family.
            module = "${ep.id}-${toString i}-ip${family}";
          })
          [
            "4"
            "6"
          ]
      ) list
    );
  probesOf = ep: if ep.port != null then portProbesOf ep else httpProbesOf ep;
  # --- Public DNS (nixlab#954) -----------------------------------------------
  # Every public and proxy name the lab serves itself: the public DNS must
  # answer its A and AAAA with the public addresses of the host it lands on
  # (directly or through a CNAME). From the same prober as the name's other
  # probes; the resolver and its DoT name come from the prober's
  # configuration (modules/public-probes.nix), so `url` stays empty.
  dnsProbes = lib.concatMap (
    ep:
    map
      (family: {
        kind = "dns";
        inherit (ep) id fqdn;
        path = " (DNS ${if family == "4" then "A" else "AAAA"})";
        inherit family;
        address = publicAddressOf ep.fqdn ep.lands family;
        prober = redirectProber ep;
        url = null;
        module = "${ep.id}-${lib.replaceStrings [ "." ] [ "-" ] ep.fqdn}-dns-ip${family}";
      })
      [
        "4"
        "6"
      ]
  ) (lib.filter (ep: ep.exposure != "mesh") web);
in
{
  probes = lib.concatMap probesOf publicEndpoints ++ redirectProbes ++ applianceProbes ++ dnsProbes;
}
