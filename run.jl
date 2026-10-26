using ArgParse
using ZomPerc

function main()
    s = ArgParseSettings()
    @add_arg_table! s begin
        "--config"
            help = "path to TOML configuration file"
            required = true
    end
    args = parse_args(s)
    println("Config: ", args["config"])
end

main()
