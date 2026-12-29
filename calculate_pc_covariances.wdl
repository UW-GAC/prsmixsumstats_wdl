version 1.0

workflow calculate_pc_covariances {
    input {
        String analysis
        String cluster
        Boolean adjusted
        String workspace_namespace
        String workspace_name
        String out_file_prefix
    }

    call find_sumstats_files {
        input:
            analysis = analysis,
            cluster = cluster,
            adjusted = adjusted,
            workspace_namespace = workspace_namespace,
            workspace_name = workspace_name
    }

    # call calculate_pc_covariances {
    #     input:
    #         sumstats_files = get_sumstats_files.sumstats_files,
    #         out_file_prefix = out_file_prefix
    # }

    output {
        #File pc_covariances_file = calculate_pc_covariances.pc_covariances_file
        Array[File] sumstats_files = find_sumstats_files.sumstats_files
    }
}

task find_sumstats_files {
    input {
        String analysis
        String cluster
        Boolean adjusted
        String workspace_namespace
        String workspace_name
    }

    String analysis_type = if adjusted then "adjusted" else "unadjusted"
    command <<<
        R << RSCRIPT
        library(AnVIL)
        BiocManager::install("AnVILGCP")
        library(AnVILGCP)
        library(tidyverse)

        sumstats = avtable(
            workspace_namespace = "~{workspace_namespace}",
            workspace_name = "~{workspace_name}",
            table_name = "sumstats_~{analysis_type}"
        ) %>%
            filter(analysis == "~{analysis}", cluster == "~{cluster}")
        print(sumstats)

        writeLines(sumstats[["sumstats_file"]], "sumstats_files.txt")


        RSCRIPT
    >>>

    output {
        Array[String] sumstats_files = read_lines("sumstats_files.txt")
    }

    runtime {
        docker: "uwgac/anvildatamodels:0.8.1"
        memory: "32 GB"
        disks: "local-disk 100 SSD"
    }
}

# task tar_files {
#     input {
#         Array[File] files
#         Array[String] file_prefixes
#         String out_tar_file_prefix
#         Int min_selected_scores
#     }

#     command <<<
#         file_array=(~{sep=' ' files})
#         file_prefix_array=(~{sep=' ' file_prefixes})

#         echo $file_array
#         echo $file_prefix_array

#         mkdir ~{out_tar_file_prefix}
#         for index in ${!file_array[*]}; do
#             # Only copy the file if the it has more than 1 line
#             line_count=$(cat ${file_array[$index]} | wc -l)
#             echo "Line count for ${file_array[$index]}: $line_count"
#             if [ "$line_count" -gt ~{min_selected_scores} ]; then
#                 echo "${file_array[$index]} -> ${file_prefix_array[$index]}.tsv"
#                 cp "${file_array[$index]}" "~{out_tar_file_prefix}/${file_prefix_array[$index]}.tsv"
#             fi
#         done

#         tar --create --file=~{out_tar_file_prefix}.tar ~{out_tar_file_prefix}

#         tar --list --file=~{out_tar_file_prefix}.tar
#     >>>

#     output {
#         File tar_file = "~{out_tar_file_prefix}.tar"
#     }

#     runtime {
#         docker: "uwgac/anvildatamodels:0.8.1"
#         memory: "32 GB"
#         disks: "local-disk 100 SSD"
#     }
# }
